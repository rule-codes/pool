#if Concurrency

    public import Array_Primitive
    public import Async_Waiter
    public import Buffer_Linear
    internal import Buffer
    internal import Buffer_Ring
    internal import Memory_Allocator_Pool
    internal import Memory_Pool
    internal import Memory_Allocator
    internal import Memory
    internal import Buffer_Shared
    internal import Storage
    internal import Store
    internal import Fixed

    extension Pool.Bounded.Shutdown where Resource: ~Copyable {

        @usableFromInline
        enum Drain: ~Copyable {

            case drain(
                [(Pool.Bounded<Resource>.Slot.Index, Pool.ID)],
                resumptions: Array_Primitive::Array<Async.Waiter.Resumption>
            )
            case alreadyShuttingDown
        }
    }
#endif
