#if Concurrency
    extension Pool.Bounded.Release where Resource: ~Copyable {

        @usableFromInline
        enum Disposition: Sendable {
            case reusable
            case invalid
        }
    }
#endif
