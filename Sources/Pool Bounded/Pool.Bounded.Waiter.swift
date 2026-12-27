#if Concurrency

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        typealias Outcome = Result<Grant, Pool.Lifecycle.Error>

        @usableFromInline
        enum Waiter {}
    }
#endif
