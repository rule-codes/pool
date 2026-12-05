#if Concurrency

    public import Array
    public import Async_Waiter
    internal import Buffer_Linear
    internal import Buffer
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    internal import Storage
    internal import Store
    internal import Fixed

    extension Pool.Bounded.Fill where Resource: ~Copyable {

        @usableFromInline

        enum Commit: ~Copyable {

            case addToPool(
                effect: Pool.Bounded<Resource>.Effect,
                skipped: Array::Array<Async.Waiter.Resumption>
            )

            case handOff(
                Async.Waiter.Resumption,
                skipped: Array::Array<Async.Waiter.Resumption>
            )

            case dispose
        }
    }
#endif
