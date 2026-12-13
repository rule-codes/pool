#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    @_spi(Internal) import Pool
    import Testing

    extension Allocations {
        // WHY: set once and never mutated; the optimizer cannot fold the counted call.
        nonisolated(unsafe) static let scope = Pool.Scope()
        // WHY: set once and never mutated; the optimizer cannot fold the counted call.
        nonisolated(unsafe) static let cardinal = Cardinal(Swift.UInt(4))
        // WHY: set once and never mutated; the optimizer cannot fold the counted call.
        nonisolated(unsafe) static let state = Async.Lifecycle.State.open

        @Test
        func `Pool.Capacity.init(_:) by hand`() {
            Self.record("Pool.Capacity.init(_:)", expected: 0) {
                do { Benchmark.consume(try Pool.Capacity(Self.cardinal)) } catch {}
            }
        }

        @Test
        func `Pool.Acquire.init(scope:) by hand`() {
            Self.record("Pool.Acquire.init(scope:)", expected: 0) {
                Benchmark.consume(Pool.Acquire<Swift.Int>(scope: Self.scope).scope)
            }
        }

        @Test
        func `Pool.Acquire.arguments by hand`() {
            let acquire = Pool.Acquire<Swift.Int>(scope: Self.scope)
            Self.record("Pool.Acquire.arguments", expected: 0) {
                Benchmark.consume(acquire.arguments)
            }
        }

        @Test
        func `Pool.Release.init(id:) by hand`() {
            let id = Pool.ID(raw: 1, scope: Self.scope)
            Self.record("Pool.Release.init(id:)", expected: 0) {
                Benchmark.consume(Pool.Release<Swift.Int>(id: id).id)
            }
        }

        @Test
        func `Pool.Release.arguments by hand`() {
            let release = Pool.Release<Swift.Int>(id: Pool.ID(raw: 1, scope: Self.scope))
            Self.record("Pool.Release.arguments", expected: 0) {
                Benchmark.consume(release.arguments)
            }
        }

        @Test
        func `Async.Lifecycle.State.isAccepting by hand`() {
            Self.record("Async.Lifecycle.State.isAccepting", expected: 0) {
                Benchmark.consume(Self.state.isAccepting)
            }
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
