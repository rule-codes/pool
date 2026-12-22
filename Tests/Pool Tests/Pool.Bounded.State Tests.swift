#if Concurrency
    import Async
    import Async_Promise
    import Async_Waiter
    import Either
    import Testing

    @testable import Pool_Bounded

    private typealias TestPool = Pool.Bounded<Int>

    @Suite
    struct `Pool.Bounded.State Tests` {

        @Test(.timeLimit(.minutes(1)))
        func `a return passes over a cancelled waiter and tells it so`() async throws {
            let bodyStarted = Async.Gate()
            let releaseBody = Async.Gate()
            let enqueued = Async.Gate()
            let pool = TestPool(capacity: 1, destroy: { _ in })
            try await pool.fill(5)

            let holder = Task {
                try await pool.acquire { resource in
                    _ = bodyStarted.open()
                    await releaseBody.wait()
                    return TestPool.Disposition.reusable(resource)
                }
            }
            await bodyStarted.wait()

            let waiter = Task {
                await withCheckedContinuation { continuation in
                    pool._state.withLock { state in
                        let flag = Async.Waiter.Flag()
                        state.addWaiter(
                            Async.Waiter.Entry<TestPool.Outcome, TestPool.Waiter.Metadata>(
                                continuation: Async.Continuation(continuation),
                                flag: flag,
                                metadata: TestPool.Waiter.Metadata()
                            )
                        )
                        _ = flag.cancel()
                    }
                    _ = enqueued.open()
                }
            }
            await enqueued.wait()
            _ = releaseBody.open()

            let outcome = await waiter.value
            guard case .failure(.cancelled) = outcome else {
                Issue.record("Expected the waiter to be told it was cancelled")
                return
            }
            let held = try await holder.value
            #expect(held == 5)
            #expect(pool.metrics.waiters == 0)
            #expect(pool.metrics.available == 1)
            await pool.shutdown()
        }
    }
#endif
