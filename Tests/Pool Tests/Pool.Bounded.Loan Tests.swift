#if Concurrency
    import Synchronization
    import Testing

    @testable import Pool_Bounded

    @Suite
    struct `Pool.Bounded.Loan Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }

    private typealias TestPool = Pool.Bounded<Int>

    extension `Pool.Bounded.Loan Tests`.Unit {
        @Test(.timeLimit(.minutes(1)))
        func `a dropped loan is back in the pool`() async throws {
            let pool = TestPool(capacity: 1, destroy: { _ in })
            try await pool.fill(41)

            do {
                var loan = try await pool.acquire()
                loan.resource += 1
                #expect(pool.metrics.available == 0)
                #expect(pool.metrics.outstanding.current == 1)
            }

            #expect(pool.metrics.available == 1)
            #expect(pool.metrics.outstanding.current == 0)
            #expect(pool.metrics.releases == 1)

            let again = try await pool.acquire()
            #expect(again.resource == 42)
            again.release()

            #expect(pool.metrics.acquisitions == 2)
            #expect(pool.metrics.releases == 2)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a discarded loan has its resource destroyed`() async throws {
            let destroyed = Atomic<Int>(0)
            let pool = TestPool(
                capacity: 1,
                destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
            )
            try await pool.fill(7)

            let loan = try await pool.acquire()
            loan.discard()
            #expect(pool.metrics.available == 0)
            #expect(pool.metrics.outstanding.current == 0)

            await pool.shutdown()
            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
            #expect(pool.metrics.closed == 1)
        }
    }

    extension `Pool.Bounded.Loan Tests`.`Edge Case` {
        @Test(.timeLimit(.minutes(1)))
        func `a shutdown begun without waiting destroys idle and lent resources`() async throws {
            let pool = TestPool(capacity: 2, destroy: { _ in })
            try await pool.fill(1)
            try await pool.fill(2)
            let loan = try await pool.acquire()

            pool.shutdown.begin()
            pool.shutdown.begin()
            #expect(pool.metrics.available == 0)
            #expect(pool.metrics.outstanding.current == 1)
            await #expect(throws: Pool.Lifecycle.Error.shutdown) {
                try await pool.acquire().release()
            }

            loan.release()
            await pool.shutdown()
            #expect(pool.metrics.closed == 2)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a shutdown begun on an empty pool is complete at once`() async throws {
            let pool = TestPool(capacity: 1, destroy: { _ in })
            pool.shutdown.begin()
            #expect(pool._state.withLock { $0.lifecycle } == .closed)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a released loan that fails the check is destroyed`() async throws {
            let destroyed = Atomic<Int>(0)
            let pool = TestPool(
                capacity: 1,
                check: { $0 >= 0 },
                destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
            )
            try await pool.fill(7)

            var loan = try await pool.acquire()
            loan.resource = -1
            loan.release()
            #expect(pool.metrics.available == 0)

            await pool.shutdown()
            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
        }

        #if DEBUG
            @Test(.timeLimit(.minutes(1)))
            func `a loan dropped during shutdown is destroyed before shutdown returns`() async throws {
                let destroyed = Atomic<Int>(0)
                let pool = TestPool(
                    capacity: 1,
                    destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
                )
                try await pool.fill(7)
                let (queued, signal) = AsyncStream<Void>.makeStream()
                pool.enqueue.withLock { $0 = { signal.yield() } }

                let loan = try await pool.acquire()
                let waiter = Task {
                    do throws(Pool.Lifecycle.Error) {
                        try await pool.acquire().release()
                        return Pool.Lifecycle.Error?.none
                    } catch {
                        return error
                    }
                }
                for await _ in queued { break }
                let shutdown = Task { await pool.shutdown() }
                #expect(await waiter.value == .shutdown)
                #expect(destroyed.load(ordering: .sequentiallyConsistent) == 0)
                loan.release()

                await shutdown.value
                #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
                #expect(pool.metrics.closed == 1)
            }
        #endif
    }

    extension `Pool.Bounded.Loan Tests`.Integration {
        #if DEBUG
            @Test(.timeLimit(.minutes(1)))
            func `waiters get a released loan's resource in arrival order`() async throws {
                let pool = TestPool(capacity: 1, destroy: { _ in })
                try await pool.fill(0)
                // SAFETY: a Mutex, not an actor: it guards only short appends and reads of this record, none across an await; no atomic holds a collection.
                let served = Mutex<[Int]>([])
                let (queued, signal) = AsyncStream<Void>.makeStream()
                pool.enqueue.withLock { $0 = { signal.yield() } }

                let holder = try await pool.acquire()
                var waiters: [Task<Void, any Swift.Error>] = []
                for arrival in 0..<4 {
                    waiters.append(
                        Task {
                            var loan = try await pool.acquire()
                            served.withLock { $0.append(arrival) }
                            loan.resource += 1
                        }
                    )
                    for await _ in queued { break }
                }

                holder.release()
                for waiter in waiters { try await waiter.value }

                #expect(served.withLock { $0 } == [0, 1, 2, 3])
                let last = try await pool.acquire()
                #expect(last.resource == 4)
                last.release()
                #expect(pool.metrics.acquisitions == 6)
                #expect(pool.metrics.releases == 6)
                await pool.shutdown()
            }
        #endif

        @Test(.timeLimit(.minutes(1)))
        func `a loan moves between tasks`() async throws {
            let pool = TestPool(capacity: 1, destroy: { _ in })
            try await pool.fill(1)
            let handover = Ownership.Slot<TestPool.Loan>()

            try await Task {
                var loan = try await pool.acquire()
                loan.resource += 1
                handover.store(__unchecked: loan)
            }.value
            #expect(pool.metrics.outstanding.current == 1)

            await Task {
                var loan = handover.take(__unchecked: ())
                loan.resource *= 10
                loan.release()
            }.value

            #expect(pool.metrics.outstanding.current == 0)
            let value = try await pool.acquire { resource in .reusable(resource) }
            #expect(value == 20)
            await pool.shutdown()
        }
    }
#endif
