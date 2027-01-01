#if Concurrency
    final class Endless: Clock {
        typealias Instant = Moment

        let start = Moment()
        let silence = AsyncStream<Void>.makeStream()
        let cancellations = AsyncStream<Void>.makeStream()

        var now: Instant { start }

        var minimumResolution: Duration { .zero }

        func sleep(until deadline: Instant, tolerance: Duration?) async throws {
            for await _ in silence.stream {}
            cancellations.continuation.yield()
            try Task.checkCancellation()
        }
    }
#endif
