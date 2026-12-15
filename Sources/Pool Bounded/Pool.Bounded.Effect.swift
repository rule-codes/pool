#if Concurrency

    internal import Array
    internal import Lock
    internal import Async
    internal import Async_Waiter

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        enum Effect: ~Copyable {

            case none

            case gate(Gate)

            case waiter(Waiter)
        }
    }
#endif
