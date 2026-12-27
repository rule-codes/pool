#if Concurrency
    import Pool_Bounded
    import Synchronization

    final class Probe: Sendable {
        struct State {
            var pool: Pool.Bounded<Int>?
            var calls = 0
            var steps: [Int: @Sendable (Pool.Bounded<Int>) -> Bool] = [:]
            var destroyed: [Int] = []
        }

        // SAFETY: a Mutex, not an actor: the check of a pool is synchronous and changes the count of its calls and its steps together.
        let state = Mutex(State())

        func at(_ call: Int, _ step: @escaping @Sendable (Pool.Bounded<Int>) -> Bool) {
            state.withLock { $0.steps[call] = step }
        }

        var destroyed: [Int] { state.withLock { $0.destroyed } }

        func eager(capacity: Pool.Capacity = 1) -> Pool.Bounded<Int> {
            adopt(Pool.Bounded(capacity: capacity, check: { _ in self.check() }, destroy: { self.destroy($0) }))
        }

        func lazy(
            create: @escaping @Sendable () async throws(Pool.Lifecycle.Error) -> sending Int
        ) -> Pool.Bounded<Int> {
            adopt(Pool.Bounded(capacity: 1, check: { _ in self.check() }, create: create, destroy: { self.destroy($0) }))
        }

        func destroy(_ value: Int) {
            state.withLock { $0.destroyed.append(value) }
        }

        func end() {
            state.withLock { $0.pool = nil }
        }

        private func adopt(_ pool: Pool.Bounded<Int>) -> Pool.Bounded<Int> {
            state.withLock { $0.pool = pool }
            return pool
        }

        private func check() -> Bool {
            let (step, pool) = state.withLock { state in
                state.calls += 1
                return (state.steps[state.calls], state.pool)
            }
            guard let step, let pool else { return true }
            return step(pool)
        }
    }

    extension Pool.Bounded where Resource == Int {
        func borrowed() async -> Result<Int, Pool.Lifecycle.Error> {
            do throws(Pool.Lifecycle.Error) {
                return .success(try await acquire().resource)
            } catch {
                return .failure(error)
            }
        }
    }
#endif
