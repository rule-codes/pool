#if Unbounded
    public import Pool

    #if !hasFeature(Embedded)
        internal import Lock

        extension Pool {

            // SAFETY: a lock, not an actor or an atomic: every caller is synchronous and takes a value out of a dictionary.
            private static let keyed = Lock<[ObjectIdentifier: [any Sendable]]>([:])
        }
    #endif

    extension Pool.Unbounded where Value: ~Copyable {

        enum Keyed<Key> {}

        // SAFETY: unsafe as `unchecked(_:)` of a stored pool is: the caller states that nothing else holds what `make` returns, and that nothing `body` returns or stores refers to it.
        @unsafe
        public static func unchecked<Key, Result: ~Copyable, Failure: Swift.Error>(
            _: Key.Type,
            _ make: () -> Value,
            to body: (borrowing Value) throws(Failure) -> Result
        ) throws(Failure) -> Result {
            #if hasFeature(Embedded)
                return try body(make())
            #else
                let key = ObjectIdentifier(Keyed<Key>.self)
                return try unsafe unchecked(
                    taking: {
                        Pool.keyed.withLock { keyed in keyed.index(forKey: key).flatMap { keyed.values[$0].popLast() } }
                            as? Kept
                    },
                    returning: { kept in
                        Pool.keyed.withLock { keyed in
                            guard let index = keyed.index(forKey: key) else {
                                keyed[key] = [kept]
                                return
                            }
                            keyed.values[index].append(kept)
                        }
                    },
                    making: make,
                    to: body
                )
            #endif
        }
    }
#endif
