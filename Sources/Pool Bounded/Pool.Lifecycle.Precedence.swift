#if Concurrency
    public import Async_Lifecycle
    public import Async_Waiter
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

        @inlinable
        public static func apply<Success>(
            lifecycle: Async.Lifecycle.State,
            reason: Async.Waiter.Flag.Reason
        ) -> Result<Success, Pool.Lifecycle.Error> {
            guard lifecycle.isOpen else { return .failure(.shutdown) }
            switch reason {
            case .cancelled: return .failure(.cancelled)
            case .timedOut: return .failure(.timeout)
            }
        }
    }
#endif
