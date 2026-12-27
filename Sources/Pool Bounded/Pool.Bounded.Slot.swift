#if Concurrency
    internal import Ownership
    public import Space

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        struct Slot {

            let entry = Entry()

            @usableFromInline
            private(set) var state = State.empty

            @usableFromInline
            private(set) var disposal: Task<Void, Never>?

            @usableFromInline
            init() {}
        }
    }

    extension Pool.Bounded.Slot where Resource: ~Copyable {

        @usableFromInline
        typealias Index = Tagged<Self, Ordinal>
    }

    extension Pool.Bounded.Slot where Resource: ~Copyable {

        mutating func move(to new: State) -> State {
            let old = state
            state = new
            disposal = nil
            return old
        }

        mutating func keep(_ task: Task<Void, Never>, for id: Pool.ID) {
            guard case .disposing(let current) = state, current == id else { return }
            disposal = task
        }
    }
#endif
