#if Concurrency
    internal import Ownership

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        struct Grant: Sendable {

            @usableFromInline
            let slot: Slot.Index

            @usableFromInline
            let id: Pool.ID

            let entry: Entry
        }
    }

    extension Pool.Bounded.Grant where Resource: ~Copyable {

        var isVacant: Bool { entry.isEmpty }

        func park(_ resource: consuming sending Resource) {
            entry.store(__unchecked: resource)
        }

        func take() -> sending Resource {
            entry.take(__unchecked: ())
        }
    }
#endif
