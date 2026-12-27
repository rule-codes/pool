#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Pool
    import Pool_Bounded
    import Testing

    extension Allocations {
        static let state = Async.Lifecycle.State.open

        static func eager() -> Pool.Bounded<Swift.Int> {
            Pool.Bounded<Swift.Int>(capacity: 2, destroy: { _ in })
        }

        static func cycle(_ pool: Pool.Bounded<Swift.Int>) async {
            do { try await pool.fill(7) } catch {}
            do { let _: Swift.Int? = try await pool.acquire { .invalid($0) } } catch {}
        }

        @Test
        func `Pool.Bounded.init(capacity:check:destroy:) by hand`() {
            Self.record("Pool.Bounded.init(capacity:check:destroy:)", expected: 9) {
                Benchmark.consume(Pool.Bounded<Swift.Int>(capacity: 2, destroy: { _ in }))
            }
        }

        @Test
        func `Pool.Bounded.init(capacity:check:create:destroy:) by hand`() {
            Self.record("Pool.Bounded.init(capacity:check:create:destroy:)", expected: 9) {
                Benchmark.consume(Pool.Bounded<Swift.Int>(capacity: 2, create: { 7 }, destroy: { _ in }))
            }
        }

        @Test
        func `Pool.Bounded.metrics by hand`() {
            let pool = Self.eager()
            Self.record("Pool.Bounded.metrics", expected: 0) {
                Benchmark.consume(pool.metrics)
            }
        }

        @Test
        func `Pool.Bounded.acquire by hand`() {
            let pool = Self.eager()
            Self.record("Pool.Bounded.acquire", expected: 0) {
                Benchmark.consume(pool.acquire)
            }
        }

        @Test
        func `Pool.Bounded.fill by hand`() {
            let pool = Self.eager()
            Self.record("Pool.Bounded.fill", expected: 0) {
                Benchmark.consume(pool.fill)
            }
        }

        @Test
        func `Pool.Bounded.shutdown by hand`() {
            let pool = Self.eager()
            Self.record("Pool.Bounded.shutdown", expected: 0) {
                Benchmark.consume(pool.shutdown)
            }
        }

        @Test
        func `Pool.Bounded.Fill.callAsFunction(_:) by hand`() {
            let pool = Self.eager()
            Self.record("Pool.Bounded.Fill.callAsFunction(_:)", expected: 4) {
                await Self.cycle(pool)
            }
        }

        @Test
        func `Pool.Bounded.Acquire.callAsFunction(_:) by hand`() {
            let pool = Self.eager()
            Self.record("Pool.Bounded.Acquire.callAsFunction(_:)", expected: 4) {
                await Self.cycle(pool)
            }
        }

        @Test
        func `Pool.Bounded.Fill.batch(_:) by hand`() {
            let pool = Self.eager()
            Self.record("Pool.Bounded.Fill.batch(_:)", expected: 4) {
                var remaining = 1
                do {
                    let filled = try await pool.fill.batch {
                        guard remaining > 0 else { return nil }
                        remaining -= 1
                        return 7
                    }
                    Benchmark.consume(filled)
                } catch {}
                do { let _: Swift.Int? = try await pool.acquire { .invalid($0) } } catch {}
            }
        }

        @Test
        func `Pool.Bounded.Shutdown.callAsFunction() by hand`() {
            Self.record("Pool.Bounded.Shutdown.callAsFunction()", expected: 13) {
                let pool = Self.eager()
                await pool.shutdown()
                Benchmark.consume(pool)
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Pool.Bounded.Acquire.callAsFunction() by hand`() async {
            let pool = Self.eager()
            do { try await pool.fill(7) } catch {}
            Self.record("Pool.Bounded.Acquire.callAsFunction()", expected: 0) {
                do { try await pool.acquire().release() } catch {}
            }
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `Pool.Bounded.Acquire.callAsFunction(within:clock:) by hand`() async {
            let pool = Self.eager()
            do { try await pool.fill(7) } catch {}
            do { try await pool.acquire(within: .seconds(1), clock: ContinuousClock()).release() } catch {}
            // CEILING: one for the closure that holds the limit and the clock.
            Self.record("Pool.Bounded.Acquire.callAsFunction(within:clock:)", expected: 1) {
                do { try await pool.acquire(within: .seconds(1), clock: ContinuousClock()).release() } catch {}
            }
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `Pool.Bounded.Shutdown.begin() by hand`() {
            Self.eager().shutdown.begin()
            let pool = Self.eager()
            // CEILING: the task that ends once the idle resources are destroyed, and what the runtime makes to start it.
            Self.record("Pool.Bounded.Shutdown.begin()", expected: 15) {
                Benchmark.consume(pool.shutdown.begin())
            }
        }

        @Test(.timeLimit(.minutes(1)))
        func `Pool.Bounded.Loan.release() by hand`() async {
            let pool = Self.eager()
            do { try await pool.fill(7) } catch {}
            Self.record("Pool.Bounded.Loan.release()", expected: 0) {
                do { try await pool.acquire().release() } catch {}
            }
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `Pool.Bounded.Loan.resource by hand`() async {
            let pool = Self.eager()
            do { try await pool.fill(7) } catch {}
            Self.record("Pool.Bounded.Loan.resource", expected: 0) {
                do { Benchmark.consume(try await pool.acquire().resource) } catch {}
            }
            await pool.shutdown()
        }

        @Test(.timeLimit(.minutes(1)))
        func `Pool.Bounded.Loan.discard() by hand`() async {
            let pool = Self.eager()
            // CEILING: each cycle fills the pool again, and a discarded loan starts the task that destroys its resource.
            Self.record("Pool.Bounded.Loan.discard()", expected: 11) {
                do {
                    try await pool.fill(7)
                    try await pool.acquire().discard()
                } catch {}
            }
            await pool.shutdown()
        }

        @Test
        func `Pool.Lifecycle.Precedence.apply(lifecycle:waiter:outcome:) by hand`() {
            Self.record("Pool.Lifecycle.Precedence.apply(lifecycle:waiter:outcome:)", expected: 0) {
                Benchmark.consume(
                    Pool.Lifecycle.Precedence.apply(
                        lifecycle: Self.state,
                        waiter: .waiting,
                        outcome: Result<Swift.Int, Pool.Lifecycle.Error>.success(42)
                    )
                )
            }
        }
    }
#endif
