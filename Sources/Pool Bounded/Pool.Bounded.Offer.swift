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

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        enum Offer: ~Copyable {

            case handOff(Async.Waiter.Resumption, skipped: Pending)

            case idle(skipped: Pending?)

            case dispose
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        typealias Pending = Array::Array<Async.Waiter.Resumption>
    }
#endif
