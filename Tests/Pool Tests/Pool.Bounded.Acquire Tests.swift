#if Concurrency
    import Synchronization
    import Testing

    import Pool
    import Pool_Bounded

    private typealias TestPool = Pool.Bounded<Int>

    private func failure(
        acquiringFrom pool: TestPool,
        within limit: Duration
    ) async -> Pool.Lifecycle.Error? {
        do throws(Pool.Lifecycle.Error) {
            _ = try await pool.acquire(within: limit, clock: ContinuousClock())
            return nil
        } catch {
            return error
        }
    }

    @Suite
    struct `Pool.Bounded.Acquire Tests` {

        @Test
        func `a limit that runs out while no resource is free fails with timeout`() async throws {
            let pool = TestPool(capacity: 1, create: { 1 }, destroy: { _ in })
            let loan = try await pool.acquire()

            #expect(await failure(acquiringFrom: pool, within: .zero) == .timeout)
            #expect(pool.metrics.waiters == 0)

            loan.release()
            await pool.shutdown()
        }

        @Test
        func `a free resource is lent though the limit is zero`() async {
            let pool = TestPool(capacity: 1, create: { 1 }, destroy: { _ in })

            #expect(await failure(acquiringFrom: pool, within: .zero) == nil)
            await pool.shutdown()
        }

        @Test
        func `beginning a shutdown answers a task that ends once the idle resources are destroyed`() async {
            let destroyed = Atomic<Int>(0)
            let pool = TestPool(
                capacity: 1,
                create: { 1 },
                destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
            )
            #expect(await failure(acquiringFrom: pool, within: .zero) == nil)

            await pool.shutdown.begin().value

            #expect(destroyed.load(ordering: .sequentiallyConsistent) == 1)
        }
    }
#endif
