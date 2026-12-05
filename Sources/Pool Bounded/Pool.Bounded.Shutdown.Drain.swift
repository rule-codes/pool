#if Concurrency

    public import Array
    public import Async_Waiter
    import Buffer_Linear
    internal import Buffer
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    internal import Storage
    internal import Store
    internal import Fixed

    extension Pool.Bounded.Shutdown where Resource: ~Copyable {

        @usableFromInline
        enum Drain: ~Copyable {

            case drain(
                [(Pool.Bounded<Resource>.Slot.Index, Pool.ID)],
                resumptions: Array::Array<Async.Waiter.Resumption>
            )
            case alreadyShuttingDown
        }
    }
#endif
