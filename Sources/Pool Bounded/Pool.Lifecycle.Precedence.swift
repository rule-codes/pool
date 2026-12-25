#if Concurrency
    public import Async_Lifecycle
    public import Pool

    extension Pool.Lifecycle {

        public enum Precedence {}
    }

    extension Pool.Lifecycle.Precedence {

        @inlinable
        public static func apply<Success>(
            lifecycle: Async.Lifecycle.State,
            waiter: Pool.Lifecycle.Waiter,
            outcome: Result<Success, Pool.Lifecycle.Error>
        ) -> Result<Success, Pool.Lifecycle.Error> {
            guard lifecycle.isOpen else { return .failure(.shutdown) }
            return waiter == .cancelled ? .failure(.cancelled) : outcome
        }
    }
#endif
