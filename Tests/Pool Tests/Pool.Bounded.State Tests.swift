#if Concurrency
    import Async
    import Async_Promise
    import Async_Waiter
    import Either
    import Standard_Library_Extensions_Test_Support
    import Testing

    @testable import Pool_Bounded

    private typealias TestPool = Pool.Bounded<Int>

    @Suite
    struct `Pool.Bounded.State Tests` {

        @Test(.hang)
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
                        state.enqueue(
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

        private func wait(in pool: TestPool, cancelled: Bool, then queued: Async.Gate) async -> TestPool.Outcome {
            await withCheckedContinuation { continuation in
                pool._state.withLock { state in
                    let flag = Async.Waiter.Flag()
                    state.enqueue(
                        Async.Waiter.Entry<TestPool.Outcome, TestPool.Waiter.Metadata>(
                            continuation: Async.Continuation(continuation),
                            flag: flag,
                            metadata: TestPool.Waiter.Metadata()
                        )
                    )
                    if cancelled { _ = flag.cancel() }
                }
                _ = queued.open()
            }
        }

        @Test(.hang)
        func `a filled resource passes a cancelled waiter and goes to the next`() async throws {
            let pool = TestPool(capacity: 1, destroy: { _ in })
            let firstQueued = Async.Gate()
            let secondQueued = Async.Gate()
            let first = Task { await wait(in: pool, cancelled: true, then: firstQueued) }
            await firstQueued.wait()
            let second = Task { await wait(in: pool, cancelled: false, then: secondQueued) }
            await secondQueued.wait()

            try await pool.fill(5)

            guard case .failure(.cancelled) = await first.value else {
                Issue.record("Expected the first waiter to be told it was cancelled")
                return
            }
            let grant = try await second.value.get()
            let value = grant.take()
            #expect(value == 5)
            #expect(pool.metrics.waiters == 0)
            #expect(await pool.release(value, to: grant, as: .reusable) == nil)
            await pool.shutdown()
        }
    }
#endif
