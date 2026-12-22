#if Concurrency
    import Synchronization
    import Testing

    import Pool_Bounded

    private typealias TestPool = Pool.Bounded<Int>

    @Suite
    struct `Pool.Bounded.Fill Tests` {

        @Test(.timeLimit(.minutes(1)))
        func `a lazy pool destroys what it is offered and refuses it`() async {
            let destroyed = Atomic<Int>(0)
            let pool = TestPool(
                capacity: 1,
                create: { 1 },
                destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
            )

            await #expect(throws: TestPool.Fill.Error.notEager) {
                try await pool.fill(1)
            }

            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a pool that shut down destroys what it is offered`() async {
            let destroyed = Atomic<Int>(0)
            let pool = TestPool(
                capacity: 1,
                destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
            )
            await pool.shutdown()

            await #expect(throws: TestPool.Fill.Error.shutdown) {
                try await pool.fill(1)
            }

            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
        }

        @Test(.timeLimit(.minutes(1)))
        func `a resource the check rejects is destroyed and leaves the slot free`() async throws {
            let destroyed = Atomic<Int>(0)
            let pool = TestPool(
                capacity: 1,
                check: { $0 > 0 },
                destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
            )

            await #expect(throws: TestPool.Fill.Error.invalid) {
                try await pool.fill(0)
            }
            try await pool.fill(1)

            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
            #expect(pool.metrics.closed == 1)
            #expect(pool.metrics.fills == 1)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `a shutdown that begins during the check destroys the resource`() async {
            let destroyed = Atomic<Int>(0)
            // SAFETY: a Mutex, not an actor: the check closure that reads the pool is synchronous.
            let target = Mutex<TestPool?>(nil)
            let pool = TestPool(
                capacity: 1,
                check: { _ in
                    target.withLock { $0 }?.shutdown.begin()
                    return true
                },
                destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
            )
            target.withLock { $0 = pool }

            await #expect(throws: TestPool.Fill.Error.shutdown) {
                try await pool.fill(1)
            }
            await pool.shutdown()

            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
            #expect(pool.metrics.closed == 1)
            target.withLock { $0 = nil }
        }
    }
#endif
