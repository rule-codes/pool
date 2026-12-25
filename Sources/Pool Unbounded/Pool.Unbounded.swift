#if Unbounded
    public import Pool

    #if !hasFeature(Embedded)
        internal import Lock
    #endif

    extension Pool {

        public final class Unbounded<Value: ~Copyable>: Sendable {

            let make: @Sendable () -> Value

            #if !hasFeature(Embedded)
                // SAFETY: a lock, not an actor or an atomic: every caller is synchronous and takes a value out of an array.
                let free = Lock<[Kept]>([])
            #endif

            public init(_ make: @escaping @Sendable () -> sending Value) {
                self.make = make
            }

            // SAFETY: unsafe because the compiler does not check what `make` returns: the caller states that nothing else holds it.
            @unsafe
            public init(unchecked: Void, _ make: @escaping @Sendable () -> Value) {
                self.make = make
            }
        }
    }

    extension Pool.Unbounded where Value: ~Copyable {

        public func lending<Result: ~Copyable, Failure: Swift.Error>(
            to body: (borrowing Value) throws(Failure) -> sending Result
        ) throws(Failure) -> sending Result {
            #if hasFeature(Embedded)
                return try body(make())
            #else
                let kept = free.withLock { $0.popLast() } ?? Kept(make())
                defer { free.withLock { $0.append(kept) } }
                return try unsafe body(kept.value)
            #endif
        }

        // SAFETY: unsafe because the compiler does not check what `body` keeps: the caller states that nothing it returns or stores refers to the value, which goes to another caller afterwards.
        @unsafe
        public func unchecked<Result: ~Copyable, Failure: Swift.Error>(
            _ body: (borrowing Value) throws(Failure) -> Result
        ) throws(Failure) -> Result {
            #if hasFeature(Embedded)
                return try body(make())
            #else
                return try unsafe Self.unchecked(
                    taking: { free.withLock { $0.popLast() } },
                    returning: { kept in free.withLock { $0.append(kept) } },
                    making: make,
                    to: body
                )
            #endif
        }
    }
#endif
