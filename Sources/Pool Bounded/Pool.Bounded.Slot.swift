#if Concurrency
    public import Space

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        struct Slot {

            @usableFromInline
            let index: Index

            @usableFromInline
            var state: State

            @usableFromInline
            var disposal: Task<Void, Never>?

            @usableFromInline
            init(index: Index) {
                self.index = index
                self.state = .empty
                self.disposal = nil
            }
        }
    }
    extension Pool.Bounded.Slot where Resource: ~Copyable {

        @usableFromInline
        typealias Index = Tagged<Self, Ordinal>
    }
#endif
