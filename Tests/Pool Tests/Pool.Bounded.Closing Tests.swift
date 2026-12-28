#if Concurrency
    import Async
    import Async_Promise
    import Either
    import Pool
    import Synchronization
    import Testing

    @testable import Pool_Bounded

    @Suite
    struct `Pool.Bounded.Closing Tests` {

        private static let close: @Sendable (Pool.Bounded<Int>) -> Bool = { pool in
            pool.shutdown.begin()
            return true
        }

        private static let closeAndReject: @Sendable (Pool.Bounded<Int>) -> Bool = { pool in
            pool.shutdown.begin()
            return false
        }

        private static let cancel: @Sendable (Pool.Bounded<Int>) -> Bool = { _ in
            unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
            return true
        }

        private final class Handle: Sendable {
            private let released: @Sendable () -> Void

            init(released: @escaping @Sendable () -> Void) {
                self.released = released
            }

            deinit {
                released()
            }
        }

        @Test
        func `a pool dropped with idle resources releases them and calls no destroy`() async throws {
            let released = Atomic<Int>(0)
            let destroyed = Atomic<Int>(0)
            do {
                let pool = Pool.Bounded<Handle>(
                    capacity: 2,
                    destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
                )
                try await pool.fill(Handle { released.add(1, ordering: .sequentiallyConsistent) })
                try await pool.fill(Handle { released.add(1, ordering: .sequentiallyConsistent) })
                #expect(pool.metrics.available == 2)
            }
            #expect(released.load(ordering: .sequentiallyConsistent) == 2)
            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 0)
        }

        @Test(.timeLimit(.minutes(1)))
        func `an idle resource the check rejects is destroyed and the next one lent`() async throws {
            let probe = Probe()
            let created = Atomic<Int>(0)
            let pool = probe.lazy(create: { created.add(1, ordering: .relaxed).newValue })
            defer { probe.end() }
            #expect(await pool.borrowed() == .success(1))
            probe.at(4) { _ in false }

            #expect(await pool.borrowed() == .success(2))

            #expect(probe.destroyed == [1])
            #expect(pool.metrics.created == 2)
            #expect(pool.metrics.closed == 1)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)), arguments: [true, false])
        func `a pool that closes while it checks a resource to lend destroys it`(isAccepted: Bool) async throws {
            let probe = Probe()
            let pool = probe.eager()
            defer { probe.end() }
            try await pool.fill(5)
            probe.at(2, isAccepted ? Self.close : Self.closeAndReject)

            #expect(await pool.borrowed() == .failure(.shutdown))

            #expect(probe.destroyed == [5])
            await pool.shutdown()
            #expect(pool.metrics.closed == 1)
            #expect(pool.metrics.cancellations == 0)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a cancelled caller learns of the shutdown that destroyed its resource`() async throws {
            let probe = Probe()
            let pool = probe.eager()
            defer { probe.end() }
            try await pool.fill(5)
            probe.at(2, Self.cancel)
            probe.at(3, Self.close)

            #expect(await Task { await pool.borrowed() }.value == .failure(.shutdown))

            #expect(probe.destroyed == [5])
            #expect(pool.metrics.cancellations == 0)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a task cancelled beforehand takes nothing`() async throws {
            let pool = Pool.Bounded<Int>(capacity: 1, destroy: { _ in })
            try await pool.fill(5)

            let outcome = await Task {
                _ = Self.cancel(pool)
                return await pool.borrowed()
            }.value

            #expect(outcome == .failure(.cancelled))
            #expect(pool.metrics.acquisitions == 0)
            #expect(pool.metrics.cancellations == 1)
            await pool.shutdown()
        }

        private func failure(
            _ pool: Pool.Bounded<Int>,
            throwing body: (Pool.Bounded<Int>) -> Void
        ) async -> Either<Pool.Lifecycle.Error, Failure>? {
            do throws(Either<Pool.Lifecycle.Error, Failure>) {
                let _: Int = try await pool.acquire { _ throws(Failure) in
                    body(pool)
                    throw Failure()
                }
                return nil
            } catch {
                return error
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a shutdown and a cancellation go before the error of the body`() async throws {
            let pool = Pool.Bounded<Int>(capacity: 2, destroy: { _ in })
            try await pool.fill(1)
            try await pool.fill(2)

            let cancelled = await Task { await failure(pool) { _ = Self.cancel($0) } }.value
            guard case .left(.cancelled) = cancelled else {
                Issue.record("Expected the cancellation, got \(String(describing: cancelled))")
                return
            }
            #expect(pool.metrics.cancellations == 1)

            let closed = await failure(pool) { $0.shutdown.begin() }
            guard case .left(.shutdown) = closed else {
                Issue.record("Expected the shutdown, got \(String(describing: closed))")
                return
            }
            await pool.shutdown()
            #expect(pool.metrics.closed == 2)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a batch ends with the error that is not a full pool`() async {
            let pool = Pool.Bounded<Int>(capacity: 1, destroy: { _ in })
            await pool.shutdown()
            await #expect(throws: Pool.Bounded<Int>.Fill.Error.shutdown) {
                try await pool.fill.batch { 1 }
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a shutdown waits for a refused resource that is being destroyed`() async throws {
            let started = Async.Gate()
            let allow = Async.Gate()
            let pool = Pool.Bounded<Int>(
                capacity: 1,
                create: { 1 },
                destroy: { _ in
                    _ = started.open()
                    await allow.wait()
                }
            )
            let fill = Task {
                _ = await #expect(throws: Pool.Bounded<Int>.Fill.Error.notEager) { try await pool.fill(2) }
            }
            await started.wait()

            pool.shutdown.begin()
            #expect(pool._state.withLock { $0.lifecycle } == .closing)
            _ = allow.open()
            await fill.value

            #expect(pool._state.withLock { $0.lifecycle } == .closed)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a resource offered to a closing pool holds up its shutdown until it is destroyed`() async throws {
            let started = Async.Gate()
            let allow = Async.Gate()
            let pool = Pool.Bounded<Int>(
                capacity: 1,
                destroy: { value in
                    guard value == 2 else { return }
                    _ = started.open()
                    await allow.wait()
                }
            )
            try await pool.fill(1)
            let loan = try await pool.acquire()
            pool.shutdown.begin()
            let fill = Task {
                _ = await #expect(throws: Pool.Bounded<Int>.Fill.Error.shutdown) { try await pool.fill(2) }
            }
            await started.wait()

            loan.discard()
            await pool.shutdown.begin().value
            #expect(pool._state.withLock { $0.lifecycle } == .closing)
            _ = allow.open()
            await fill.value

            #expect(pool._state.withLock { $0.lifecycle } == .closed)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a shutdown waits for a resource that is being created`() async {
            let started = Async.Gate()
            let allow = Async.Gate()
            let pool = Pool.Bounded<Int>(
                capacity: 1,
                create: {
                    _ = started.open()
                    await allow.wait()
                    return 1
                },
                destroy: { _ in }
            )
            let caller = Task { await pool.borrowed() }
            await started.wait()

            pool.shutdown.begin()
            #expect(pool._state.withLock { $0.lifecycle } == .closing)
            _ = allow.open()

            #expect(await caller.value == .failure(.shutdown))
            #expect(pool._state.withLock { $0.lifecycle } == .closed)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `the task of a begun shutdown stands for each resource still being destroyed`() async throws {
            let allow = Async.Gate()
            let pool = Pool.Bounded<Int>(capacity: 2, destroy: { _ in await allow.wait() })
            try await pool.fill(1)
            try await pool.fill(2)

            let ended = pool.shutdown.begin()
            #expect(pool._state.withLock { $0.disposals.count } == 2)
            _ = allow.open()
            await ended.value

            #expect(pool.metrics.closed == 2)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a creation that ends after the pool closed gives no resource`() async {
            let probe = Probe()
            let failing = probe.lazy(create: { () throws(Pool.Lifecycle.Error) -> Int in
                probe.state.withLock { $0.pool }?.shutdown.begin()
                throw .creationFailed
            })
            #expect(await failing.borrowed() == .failure(.shutdown))
            await failing.shutdown()

            let late = probe.lazy(create: {
                probe.state.withLock { $0.pool }?.shutdown.begin()
                return 3
            })
            #expect(await late.borrowed() == .failure(.shutdown))
            #expect(probe.destroyed == [3])
            #expect(late.metrics.created == 0)
            #expect(late.metrics.closed == 1)
            await late.shutdown()
            probe.end()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a new resource rejected while the pool closes is destroyed`() async {
            let probe = Probe()
            let pool = probe.lazy(create: { 4 })
            defer { probe.end() }
            probe.at(1, Self.closeAndReject)

            #expect(await pool.borrowed() == .failure(.shutdown))

            #expect(probe.destroyed == [4])
            await pool.shutdown()
        }

        private func suspended(_ pool: Pool.Bounded<Int>) async -> Pool.Lifecycle.Error? {
            do throws(Pool.Lifecycle.Error) {
                let grant = try await pool.suspendForSlot()
                _ = await pool.release(grant.take(), to: grant, as: .reusable)
                return nil
            } catch {
                return error
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `a caller about to wait sees what changed since it looked`() async throws {
            let pool = Pool.Bounded<Int>(capacity: 1, destroy: { _ in })
            let cancelled = await Task {
                _ = Self.cancel(pool)
                return await suspended(pool)
            }.value
            #expect(cancelled == .cancelled)

            try await pool.fill(1)
            #expect(await suspended(pool) == nil)
            #expect(pool.metrics.acquisitions == 1)

            await pool.shutdown()
            #expect(await suspended(pool) == .shutdown)
        }

        @Test
        func `a disposal is kept only for the resource it destroys`() async throws {
            let pool = Pool.Bounded<Int>(capacity: 1, destroy: { _ in })
            let kept = pool._state.withLock { state in
                guard let first = state.reserve(scope: pool.scope) else { return [-1] }
                var counts: [Int] = []
                state.keep(Task {}, of: first)
                counts.append(state.disposals.count)
                state.transition(slot: first.slot, to: .disposing(first.id))
                state.keep(Task {}, of: first)
                counts.append(state.disposals.count)
                state.transition(slot: first.slot, to: .empty)
                counts.append(state.disposals.count)
                guard let second = state.reserve(scope: pool.scope) else { return [-2] }
                state.transition(slot: second.slot, to: .disposing(second.id))
                state.keep(Task {}, of: first)
                counts.append(state.disposals.count)
                state.transition(slot: second.slot, to: .empty)
                return counts
            }
            #expect(kept == [0, 1, 0, 0])
        }

        @Test
        func `a slot fits the size the largest capacity counts on`() {
            #expect(MemoryLayout<Pool.Bounded<Int>.Slot>.stride <= 256)
            #expect(MemoryLayout<Pool.Bounded<Int>.Grant>.stride <= 256)
        }

        #if DEBUG
            @Test(.timeLimit(.minutes(1)))
            func `a filled resource goes to the caller that waits`() async throws {
                let pool = Pool.Bounded<Int>(capacity: 1, destroy: { _ in })
                let (queued, signal) = AsyncStream<Void>.makeStream()
                pool.enqueue.withLock { $0 = { signal.yield() } }
                let waiter = Task { await pool.borrowed() }
                for await _ in queued { break }
                #expect(pool.metrics.waiters == 1)

                try await pool.fill(9)

                #expect(await waiter.value == .success(9))
                #expect(pool.metrics.fills == 1)
                #expect(pool.metrics.acquisitions == 1)
                #expect(pool.metrics.created == 0)
                #expect(pool.metrics.outstanding.peak == 1)
                await pool.shutdown()
            }

            private func replacing(
                _ probe: Probe,
                then resume: @escaping @Sendable (Pool.Bounded<Int>, Task<Result<Int, Pool.Lifecycle.Error>, Never>) async -> Void
            ) async throws -> (Pool.Bounded<Int>, Result<Int, Pool.Lifecycle.Error>) {
                let created = Atomic<Int>(0)
                let started = Async.Gate()
                let allow = Async.Gate()
                let pool = probe.lazy(create: {
                    let number = created.add(1, ordering: .relaxed).newValue
                    if number == 2 {
                        _ = started.open()
                        await allow.wait()
                    }
                    return number
                })
                let (queued, signal) = AsyncStream<Void>.makeStream()
                pool.enqueue.withLock { $0 = { signal.yield() } }
                let held = Async.Gate()
                let discard = Async.Gate()
                let holder = Task {
                    do throws(Either<Pool.Lifecycle.Error, Never>) {
                        let _: Int = try await pool.acquire { value in
                            _ = held.open()
                            await discard.wait()
                            return .invalid(value)
                        }
                        return Pool.Lifecycle.Error?.none
                    } catch {
                        switch error {
                        case .left(let lifecycle): return lifecycle
                        }
                    }
                }
                await held.wait()
                let waiter = Task { await pool.borrowed() }
                for await _ in queued { break }
                _ = discard.open()
                await started.wait()
                await resume(pool, waiter)
                let outcome = await waiter.value
                _ = allow.open()
                #expect(await holder.value == (pool._state.withLock { $0.lifecycle.isOpen } ? nil : .shutdown))
                return (pool, outcome)
            }

            @Test(.timeLimit(.minutes(1)))
            func `a replacement nobody waits for any more stays in the pool`() async throws {
                let probe = Probe()
                let (pool, outcome) = try await replacing(probe) { _, waiter in waiter.cancel() }
                defer { probe.end() }
                #expect(outcome == .failure(.cancelled))
                #expect(pool.metrics.available == 1)
                #expect(pool.metrics.created == 2)
                #expect(await pool.borrowed() == .success(2))
                #expect(probe.destroyed == [1])
                await pool.shutdown()
            }

            @Test(.timeLimit(.minutes(1)))
            func `a replacement that comes after the pool closed is destroyed`() async throws {
                let probe = Probe()
                let (pool, outcome) = try await replacing(probe) { pool, _ in pool.shutdown.begin() }
                defer { probe.end() }
                #expect(outcome == .failure(.shutdown))
                await pool.shutdown()
                #expect(probe.destroyed == [1, 2])
                #expect(pool.metrics.created == 1)
                #expect(pool.metrics.closed == 2)
            }
        #endif
    }
#endif
