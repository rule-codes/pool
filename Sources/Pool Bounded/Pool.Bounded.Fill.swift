#if Concurrency
    internal import Array
    internal import Lock
    internal import Async
    internal import Async_Lifecycle
    internal import Async_Waiter
    internal import Space
    public import Index
    internal import Ownership

    internal import Synchronization
    internal import Buffer
    internal import Buffer_Linear
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    internal import Storage
    internal import Store

    extension Pool.Bounded where Resource: ~Copyable {

        public var fill: Fill {
            Fill(pool: self)
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        public struct Fill: Sendable {
            @usableFromInline
            let pool: Pool.Bounded<Resource>

            @usableFromInline
            init(pool: Pool.Bounded<Resource>) {
                self.pool = pool
            }
        }
    }

    extension Pool.Bounded.Fill where Resource: ~Copyable {

        nonisolated(nonsending)
            public func callAsFunction(
                _ resource: consuming sending Resource
            ) async throws(Pool.Bounded<Resource>.Fill.Error)
        {

            let action: Action = pool._state.withLock { state in
                let refusal: Pool.Bounded<Resource>.Fill.Error
                if case .lazy = pool.policy {
                    refusal = .notEager
                } else if !state.lifecycle.isOpen {
                    refusal = .shutdown
                } else if let grant = state.reserve(scope: pool.scope) {
                    return .install(grant)
                } else {
                    refusal = .full
                }
                state.disposing += 1
                return .refuse(refusal)
            }

            switch action {
            case .refuse(let error):
                await pool.destructor(resource)
                pool._state.withLock { state in state.disposing -= 1 }
                pool.finish()
                throw error

            case .install(let grant):
                var resource = resource
                guard pool.accepts(&resource) else {
                    await pool.reject(resource, for: grant)
                    await pool.complete(disposalOf: grant)
                    throw .invalid
                }
                guard await pool.place(resource, in: grant) else { throw .shutdown }
            }
        }
    }

    extension Pool.Bounded.Fill where Resource: ~Copyable {

        nonisolated(nonsending)
            public func batch(
                _ produce: () -> Resource?
            ) async throws(Pool.Bounded<Resource>.Fill.Error) -> Index<Resource>.Count
        {
            var count: Index<Resource>.Count = .zero

            while let resource = produce() {
                do throws(Pool.Bounded<Resource>.Fill.Error) {
                    try await self(resource)
                    count = count.add.saturating(.one)
                } catch .full {

                    break
                } catch {
                    throw error
                }
            }

            return count
        }
    }
#endif
