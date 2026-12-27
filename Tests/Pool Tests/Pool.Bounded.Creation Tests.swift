#if Concurrency
    import Async
    import Async_Promise
    import Either
    import Synchronization
    import Testing

    @testable import Pool_Bounded

    private typealias TestPool = Pool.Bounded<Int>

    private func failure(acquiringFrom pool: TestPool) async -> Pool.Lifecycle.Error? {
        do throws(Either<Pool.Lifecycle.Error, Never>) {
            let _: Int = try await pool.acquire { TestPool.Disposition.reusable($0) }
            return nil
        } catch {
            switch error {
            case .left(let lifecycle):
                return lifecycle
            }
        }
    }

    @Suite
    struct `Pool.Bounded.Creation Tests` {

        @Test(.timeLimit(.minutes(1)))
        func `a creation that fails fails the acquisition and frees the slot`() async {
            let attempts = Atomic<Int>(0)
            let pool = TestPool(
                capacity: 1,
                create: { () throws(Pool.Lifecycle.Error) -> Int in
                    attempts.add(1, ordering: .sequentiallyConsistent)
                    throw .creationFailed
                },
                destroy: { _ in }
            )

            #expect(await failure(acquiringFrom: pool) == .creationFailed)
            #expect(await failure(acquiringFrom: pool) == .creationFailed)

            #expect(attempts.load(ordering: .sequentiallyConsistent) == 2)
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `an idle resource is lent before another is created`() async {
            let pool = TestPool(capacity: 2, create: { 1 }, destroy: { _ in })

            #expect(await failure(acquiringFrom: pool) == nil)
            #expect(await failure(acquiringFrom: pool) == nil)

            #expect(pool.metrics.created == 1)
            #expect(pool.metrics.acquisitions == 2)
            await pool.shutdown()
        }

        #if DEBUG
            @Test(.timeLimit(.minutes(1)))
            func `a replacement the check rejects fails the queued acquisition`() async throws {
                let firstBody = Async.Gate()
                let releaseFirst = Async.Gate()
                let waiterEnqueued = Async.Gate()
                let created = Atomic<Int>(0)
                let destroyed = Atomic<Int>(0)
                let pool = TestPool(
                    capacity: 1,
                    check: { $0 < 2 },
                    create: { created.add(1, ordering: .sequentiallyConsistent).newValue },
                    destroy: { _ in destroyed.add(1, ordering: .sequentiallyConsistent) }
                )

                let first = Task {
                    try await pool.acquire { resource in
                        _ = firstBody.open()
                        await releaseFirst.wait()
                        return TestPool.Disposition.invalid(resource)
                    }
                }
                await firstBody.wait()

                pool.enqueue.withLock { $0 = { waiterEnqueued.open() } }
                let second = Task { await failure(acquiringFrom: pool) }
                await waiterEnqueued.wait()
                _ = releaseFirst.open()

                let firstValue = try await first.value
                #expect(firstValue == 1)
                #expect(await second.value == .creationFailed)
                #expect(destroyed.load(ordering: .sequentiallyConsistent) == 2)
                await pool.shutdown()
            }
        #endif
    }
#endif
