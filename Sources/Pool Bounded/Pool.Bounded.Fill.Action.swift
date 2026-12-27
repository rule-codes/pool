#if Concurrency

    extension Pool.Bounded.Fill where Resource: ~Copyable {

        @usableFromInline
        enum Action {

            case refuse(Pool.Bounded<Resource>.Fill.Error)

            case install(Pool.Bounded<Resource>.Grant)
        }
    }
#endif
