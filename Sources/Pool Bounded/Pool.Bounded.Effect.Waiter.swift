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

    extension Pool.Bounded.Effect where Resource: ~Copyable {

        @usableFromInline
        enum Waiter: ~Copyable {

            case resume(Async.Waiter.Resumption)

            case batch(Array::Array<Async.Waiter.Resumption>)
        }
    }
#endif
