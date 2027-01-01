#if Concurrency
    @testable import Pool_Bounded
    import Synchronization
    import Standard_Library_Extensions_Test_Support
    import Testing

    private final class Recorder: Clock {
        struct Refusal: Swift.Error {}

        typealias Instant = Moment

        // SAFETY: a Mutex, not an actor: `now` and the reads of the test are synchronous.
        let slept = Mutex<[Duration]>([])
        let refuses: Bool
        let start = Moment()
        let sleeps = AsyncStream<Void>.makeStream()

        init(refuses: Bool = false) { self.refuses = refuses }

        var now: Instant { start }

        var minimumResolution: Duration { .zero }

        func sleep(until deadline: Instant, tolerance: Duration?) async throws {
            slept.withLock { $0.append(start.duration(to: deadline)) }
            sleeps.continuation.yield()
            if refuses { throw Refusal() }
        }
    }

    @Suite
    struct `Pool.Bounded.Limit Tests` {

        @Test(.hang)
        func `a limit is slept in full, a day at a time`() async throws {
            let clock = Recorder()
            let pool = Pool.Bounded<Int>(capacity: 1, destroy: { _ in })

            await #expect(throws: Pool.Lifecycle.Error.timeout) {
                try await pool.acquire(within: .seconds(200_000), clock: clock).release()
            }

            #expect(clock.slept.withLock { $0 } == [.seconds(86_400), .seconds(86_400), .seconds(27_200)])
            #expect(pool.metrics.waiters == 0)
        }

        @Test(.hang)
        func `a limit below zero has run out`() async {
            let clock = Recorder()
            let pool = Pool.Bounded<Int>(capacity: 1, destroy: { _ in })

            await #expect(throws: Pool.Lifecycle.Error.timeout) {
                try await pool.acquire(within: Duration(attoseconds: .min), clock: clock).release()
            }

            #expect(clock.slept.withLock { $0 }.isEmpty)
        }

        #if DEBUG
            @Test(.hang, arguments: [Duration.seconds(Int64.max), Duration(attoseconds: .max)])
            func `a limit longer than a clock can state waits until a resource is free`(limit: Duration) async throws {
                let pool = Pool.Bounded<Int>(capacity: 1, create: { 7 }, destroy: { _ in })
                let (queued, signal) = AsyncStream<Void>.makeStream()
                pool.enqueue.withLock { $0 = { signal.yield() } }
                let loan = try await pool.acquire()

                let second = Task { try await pool.acquire(within: limit, clock: Endless()).resource }
                for await _ in queued { break }
                loan.release()

                #expect(try await second.value == 7)
                await pool.shutdown()
            }

            @Test(.hang)
            func `the clock stops once a resource is lent`() async throws {
                let clock = Endless()
                let pool = Pool.Bounded<Int>(capacity: 1, create: { 7 }, destroy: { _ in })
                let (queued, signal) = AsyncStream<Void>.makeStream()
                pool.enqueue.withLock { $0 = { signal.yield() } }
                let loan = try await pool.acquire()

                let second = Task { try await pool.acquire(within: .seconds(1), clock: clock).resource }
                for await _ in queued { break }
                loan.release()

                #expect(try await second.value == 7)
                for await _ in clock.cancellations.stream { break }
                await pool.shutdown()
            }

            @Test(.hang)
            func `a clock that stops sleeping before the limit does not end the wait`() async throws {
                let clock = Recorder(refuses: true)
                let pool = Pool.Bounded<Int>(capacity: 1, create: { 7 }, destroy: { _ in })
                let (queued, signal) = AsyncStream<Void>.makeStream()
                pool.enqueue.withLock { $0 = { signal.yield() } }
                let loan = try await pool.acquire()

                let second = Task { try await pool.acquire(within: .seconds(1), clock: clock).resource }
                for await _ in queued { break }
                for await _ in clock.sleeps.stream { break }
                loan.release()

                #expect(try await second.value == 7)
                await pool.shutdown()
            }
        #endif
    }
#endif
