#if Concurrency

    extension Pool.Bounded.Acquire where Resource: ~Copyable {

        @usableFromInline
        enum Action {

            case create(Pool.Bounded<Resource>.Grant, Pool.Bounded<Resource>.Creation)

            case suspend

            case shutdown
        }
    }
#endif
