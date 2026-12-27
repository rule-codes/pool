#if Concurrency
    import Either
    import Fixed
    import Synchronization
    import Testing

    @testable import Pool_Bounded
    @_spi(Internal) @testable import Pool

    private typealias TestPool = Pool.Bounded<Int>

    private func makePrefilled(_ value: Int) -> TestPool {
        let pool = TestPool(capacity: 1, destroy: { _ in })
        pool._state.withLock { state in
            let id = state.nextID(scope: pool.scope)
            let entry = pool.entries.underlying[0]
            entry.store(__unchecked: value)
            state.transition(slot: 0, to: .available(id))
            state.pushAvailable(0)
        }
        return pool
    }

    private final class Counter: Sendable {
        // SAFETY: a Mutex, not an actor: these fields change together in one step with no await inside; no atomic holds them.
        let state = Mutex(State())
    }

    extension Counter {
        struct State {
            var count = 0
            var waiters: [(threshold: Int, continuation: CheckedContinuation<Void, Never>)] = []
        }

        @discardableResult
        func bump() -> Int {
            let (count, ready) = state.withLock { state in
                state.count += 1
                let count = state.count
                let ready = state.waiters.filter { $0.threshold <= count }
                state.waiters.removeAll { $0.threshold <= count }
                return (count, ready.map(\.continuation))
            }
            for continuation in ready { continuation.resume() }
            return count
        }

        var value: Int { state.withLock { $0.count } }

        func wait(reaching threshold: Int) async {
            await withCheckedContinuation { continuation in
                let reached = state.withLock { state in
                    guard state.count < threshold else { return true }
                    state.waiters.append((threshold, continuation))
                    return false
                }
                if reached { continuation.resume() }
            }
        }
    }

    #if DEBUG
        extension `Pool.Bounded Tests` {
            @Test(.timeLimit(.minutes(1)), arguments: [8, 24])
            func `capacity-1 hand-off chain: every waiter resumes exactly once`(width: Int) async throws {
                let pool = makePrefilled(7)
                let bodies = Counter()
                let queued = Counter()
                pool.enqueue.withLock { $0 = { queued.bump() } }
                let results = await withTaskGroup(of: Int?.self, returning: [Int?].self) { group in
                    for _ in 0..<width {
                        group.addTask {
                            do throws(Either<Pool.Lifecycle.Error, Never>) {
                                return try await pool.acquire { resource in
                                    if bodies.bump() == 1 {
                                        await queued.wait(reaching: width - 1)
                                    }
                                    return .reusable(resource &* 2)
                                }
                            } catch {
                                return nil
                            }
                        }
                    }
                    var out: [Int?] = []
                    for await r in group { out.append(r) }
                    return out
                }
                #expect(results.count == width)
                #expect(results.allSatisfy { $0 == 14 })
                #expect(bodies.value == width)
                let metrics = pool.metrics
                #expect(metrics.acquisitions == UInt64(width))
                #expect(metrics.releases == UInt64(width))
                #expect(metrics.outstanding.current == 0)
                let after = try await pool.acquire { .reusable($0 &+ 1) }
                #expect(after == 8)
                await pool.shutdown()
            }

            @Test(.timeLimit(.minutes(1)))
            func `cancellation races resumption without losing the resource`() async throws {
                let pool = makePrefilled(3)
                let release = Counter()
                let occupantRunning = Counter()
                let occupant = Task {
                    try await pool.acquire { resource in
                        occupantRunning.bump()
                        await release.wait(reaching: 1)
                        return .reusable(resource)
                    }
                }
                await occupantRunning.wait(reaching: 1)

                let completions = Counter()
                let cancellations = Counter()
                let queued = Counter()
                pool.enqueue.withLock { $0 = { queued.bump() } }
                var waiters: [Task<Void, Never>] = []
                for _ in 0..<12 {
                    waiters.append(
                        Task {
                            do throws(Either<Pool.Lifecycle.Error, Never>) {
                                _ = try await pool.acquire { resource in .reusable(resource) }
                                completions.bump()
                            } catch {
                                cancellations.bump()
                            }
                        }
                    )
                }
                await queued.wait(reaching: 12)
                for (index, waiter) in waiters.enumerated() where index % 2 == 0 {
                    waiter.cancel()
                }
                release.bump()
                for waiter in waiters { await waiter.value }
                _ = try await occupant.value

                #expect(completions.value + cancellations.value == 12)
                #expect(completions.value >= 6)
                let metrics = pool.metrics
                #expect(metrics.releases == metrics.acquisitions)
                #expect(metrics.outstanding.current == 0)
                #expect(metrics.cancellations == UInt64(cancellations.value))
                #expect(metrics.closed == 0)

                let after = try await pool.acquire { .reusable($0 &* 10) }
                #expect(after == 30)
                await pool.shutdown()
            }

            @Test(.timeLimit(.minutes(1)))
            func `shutdown drains every pending waiter and completes after the holder releases`()
                async throws
            {
                let pool = makePrefilled(5)
                let release = Counter()
                let occupantRunning = Counter()
                let occupant = Task {
                    do throws(Either<Pool.Lifecycle.Error, Never>) {
                        let value = try await pool.acquire { resource in
                            occupantRunning.bump()
                            await release.wait(reaching: 1)
                            return .reusable(resource)
                        }
                        return Result<Int, Pool.Lifecycle.Error>.success(value)
                    } catch {
                        switch error {
                        case .left(let lifecycle):
                            return .failure(lifecycle)
                        }
                    }
                }
                await occupantRunning.wait(reaching: 1)

                let drained = Counter()
                let unexpected = Counter()
                let queued = Counter()
                pool.enqueue.withLock { $0 = { queued.bump() } }
                var waiters: [Task<Void, Never>] = []
                for _ in 0..<10 {
                    waiters.append(
                        Task {
                            do throws(Either<Pool.Lifecycle.Error, Never>) {
                                _ = try await pool.acquire { resource in .reusable(resource) }
                                unexpected.bump()
                            } catch {
                                drained.bump()
                            }
                        }
                    )
                }
                await queued.wait(reaching: 10)

                let shutdown = Task { await pool.shutdown() }
                for waiter in waiters { await waiter.value }
                #expect(drained.value == 10)
                #expect(unexpected.value == 0)

                release.bump()
                switch await occupant.value {
                case .failure(.shutdown):
                    break

                case .failure(let other):
                    Issue.record("Expected shutdown, got \(other)")

                case .success:
                    Issue.record("Expected concurrent shutdown")
                }
                await shutdown.value

                do throws(Either<Pool.Lifecycle.Error, Never>) {
                    _ = try await pool.acquire { resource in .reusable(resource) }
                    #expect(Bool(false), "acquire after shutdown must throw")
                } catch {
                    #expect(Bool(true))
                }
                let metrics = pool.metrics
                #expect(metrics.outstanding.current == 0)
            }

            @Test(.timeLimit(.minutes(1)))
            func `suspend racing disposal completion claims the empty lazy slot`()
                async throws(Pool.Lifecycle.Error)
            {

                let created = Counter()
                let pool = TestPool(
                    capacity: 1,
                    create: { () throws(Pool.Lifecycle.Error) -> Int in
                        created.bump()
                        return created.value &* 10
                    },
                    destroy: { _ in }
                )

                let first: Int
                do throws(Either<Pool.Lifecycle.Error, Never>) {
                    first = try await pool.acquire { resource in .invalid(resource) }
                } catch {
                    switch error {
                    case .left(let lifecycle):
                        throw lifecycle
                    }
                }
                #expect(first == 10)
                #expect(created.value == 1)

                let enqueued = Counter()
                pool.enqueue.withLock { $0 = { enqueued.bump() } }

                let (slot, id) = try await pool.suspendForSlot()
                let entry = pool.entries.underlying[0]
                let value = entry.take(__unchecked: ())
                #expect(value == 20)
                #expect(enqueued.value == 0)
                #expect(created.value == 2)
                _ = await pool.release(value, from: slot, id: id, as: .reusable)

                let metrics = pool.metrics
                #expect(metrics.acquisitions == 2)
                #expect(metrics.outstanding.current == 0)
                await pool.shutdown()
            }
        }
    #endif
#endif
