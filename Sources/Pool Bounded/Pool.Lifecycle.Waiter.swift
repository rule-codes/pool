#if Concurrency
    public import Pool

    extension Pool.Lifecycle {

        public enum Waiter: Sendable, Hashable {
            case waiting
            case cancelled
        }
    }
#endif
