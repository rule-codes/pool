#if Concurrency

    internal import Async_Lifecycle
    internal import Lock
    public import Either
    internal import Ownership

    extension Pool.Bounded where Resource: ~Copyable {

        public var acquire: Acquire {
            Acquire(pool: self)
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        public struct Acquire: Sendable {
            @usableFromInline
            let pool: Pool.Bounded<Resource>

            @usableFromInline
            init(pool: Pool.Bounded<Resource>) {
                self.pool = pool
            }
        }
    }

    extension Pool.Bounded.Acquire where Resource: Sendable & ~Copyable {

        nonisolated(nonsending) public func callAsFunction() async throws(Pool.Lifecycle.Error)
            -> sending Pool.Bounded<Resource>.Loan
        {
            Pool.Bounded<Resource>.Loan(lease: try await lease())
        }

        nonisolated(nonsending) public func callAsFunction(
            within limit: Swift.Duration,
            clock: some _Concurrency.Clock<Swift.Duration>
        ) async throws(Pool.Lifecycle.Error) -> sending Pool.Bounded<Resource>.Loan {
            Pool.Bounded<Resource>.Loan(
                lease: try await lease(expiry: {
                    var remaining = limit
                    while remaining > .zero {
                        let step = min(remaining, .seconds(86_400))
                        do { try await clock.sleep(for: step) } catch { return false }
                        remaining -= step
                    }
                    return true
                })
            )
        }
    }

    extension Pool.Bounded.Acquire where Resource: ~Copyable {

        @usableFromInline
        nonisolated(nonsending) func lease(
            expiry: (@Sendable () async -> Bool)? = nil
        ) async throws(Pool.Lifecycle.Error)
            -> sending Pool.Bounded<Resource>.Lease
        {
            while true {
                guard !Task.isCancelled else { throw pool.cancellation() }
                let grant: Pool.Bounded<Resource>.Grant
                if let idle = pool.lend() {
                    grant = idle
                } else {
                    do throws(Pool.Lifecycle.Error) {
                        grant = try await pool.acquireSlot(expiry: expiry)
                    } catch {
                        throw error == .cancelled ? pool.cancellation() : error
                    }
                }
                var resource = grant.take()

                guard pool.accepts(&resource) else {
                    if let error = await pool.release(resource, to: grant, as: .invalid) {
                        throw error
                    }
                    continue
                }

                let isShutdown = pool._state.withLock { state in
                    !state.lifecycle.isOpen
                }
                if isShutdown {
                    _ = await pool.release(resource, to: grant, as: .invalid)
                    throw .shutdown
                }
                if Task.isCancelled {
                    if let error = await pool.release(resource, to: grant, as: .reusable) {
                        throw error
                    }
                    throw pool.cancellation()
                }

                return Pool.Bounded<Resource>.Lease(resource: resource, pool: pool, grant: grant)
            }
        }

        nonisolated(nonsending) public func callAsFunction<T: ~Copyable, E: Swift::Error>(
            _ body:
                nonisolated(nonsending) (inout sending Resource) async throws(E)
                -> sending Pool.Bounded<Resource>.Disposition<T>
        ) async throws(Either<Pool.Lifecycle.Error, E>) -> sending T {
            var lease: Pool.Bounded<Resource>.Lease
            do throws(Pool.Lifecycle.Error) {
                lease = try await self.lease()
            } catch {
                throw .left(error)
            }
            let grant = lease.grant

            let disposition: Pool.Bounded<Resource>.Disposition<T>
            do throws(E) {
                disposition = try await body(&lease.resource)
            } catch {
                if let releaseError = await pool.release(lease.resource, to: grant, as: .invalid) {
                    throw .left(releaseError)
                }
                if Task.isCancelled {
                    throw .left(pool.cancellation())
                }
                throw .right(error)
            }

            let cancelled = Task.isCancelled
            let value: T
            let release: Pool.Bounded<Resource>.Release.Disposition
            switch consume disposition {
            case .reusable(let returned):
                value = returned
                release = .reusable

            case .invalid(let returned):
                value = returned
                release = .invalid
            }

            if let error = await pool.release(lease.resource, to: grant, as: release) {
                throw .left(error)
            }
            if cancelled {
                throw .left(pool.cancellation())
            }
            return value
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        func cancellation() -> Pool.Lifecycle.Error {
            _state.withLock { state in state.metrics.cancellations += 1 }
            return .cancelled
        }
    }
#endif
