#if Concurrency

    public import Array_Primitive
    public import Async_Waiter
    internal import Buffer_Linear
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

    extension Pool.Bounded.Fill where Resource: ~Copyable {

        @usableFromInline

        enum Commit: ~Copyable {

            case addToPool(
                effect: Pool.Bounded<Resource>.Effect,
                skipped: Array_Primitive::Array<Async.Waiter.Resumption>
            )

            case handOff(
                Async.Waiter.Resumption,
                skipped: Array_Primitive::Array<Async.Waiter.Resumption>
            )

            case dispose
        }
    }
#endif
