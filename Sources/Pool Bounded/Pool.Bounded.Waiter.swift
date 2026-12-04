#if Concurrency
    internal import Space

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        typealias Outcome = Result<(Slot.Index, Pool.ID), Pool.Lifecycle.Error>

        @usableFromInline
        enum Waiter {}
    }
#endif
