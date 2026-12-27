#if Concurrency

    extension Pool.Bounded.Shutdown where Resource: ~Copyable {

        @usableFromInline
        enum Drain: ~Copyable {

            case drain(
                [Pool.Bounded<Resource>.Grant],
                resumptions: Pool.Bounded<Resource>.Pending,
                effect: Pool.Bounded<Resource>.Effect
            )
            case alreadyShuttingDown
        }
    }
#endif
