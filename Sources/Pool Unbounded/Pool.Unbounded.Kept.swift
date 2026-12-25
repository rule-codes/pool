#if Unbounded && !hasFeature(Embedded)
    internal import Pool

    extension Pool.Unbounded where Value: ~Copyable {

        final class Kept: Sendable {
            // SAFETY: a value is nobody else's when it enters, by the type of `make` or by the word of an unsafe caller, and is out of its pool for as long as it is lent, so one caller at a time reaches it.
            nonisolated(unsafe) let value: Value

            init(_ value: consuming Value) {
                unsafe self.value = value
            }
        }

        @unsafe
        static func unchecked<Result: ~Copyable, Failure: Swift.Error>(
            taking take: () -> Kept?,
            returning give: (Kept) -> Void,
            making make: () -> Value,
            to body: (borrowing Value) throws(Failure) -> Result
        ) throws(Failure) -> Result {
            let kept = take() ?? Kept(make())
            defer { give(kept) }
            return try unsafe body(kept.value)
        }
    }
#endif
