#if Unbounded
    import Pool_Unbounded
    import Synchronization
    import Testing

    @Suite
    struct `Pool.Unbounded Tests` {

        struct Refusal: Swift.Error {}

        final class Counted: Sendable {
            let number: Int

            init(_ builds: borrowing Atomic<Int>) {
                number = builds.add(1, ordering: .relaxed).newValue
            }
        }

        struct Unique: ~Copyable {
            let number: Int
        }

        enum First {}

        enum Second {}

        final class Builds: Sendable {
            let count = Atomic<Int>(0)

            func pool() -> Pool.Unbounded<Counted> {
                Pool.Unbounded { Counted(self.count) }
            }
        }

        @Test
        func `a value given back is lent again`() {
            let builds = Builds()
            let pool = builds.pool()
            for _ in 0..<3 {
                #expect(pool.lending { $0.number } == 1)
            }
            #expect(builds.count.load(ordering: .relaxed) == 1)
        }

        @Test
        func `a call inside a call gets a value of its own`() {
            let pool = Builds().pool()
            let numbers = pool.lending { outer in
                [outer.number, pool.lending { $0.number }]
            }
            #expect(numbers == [1, 2])
        }

        @Test
        func `a value goes back after a thrown error`() {
            let builds = Builds()
            let pool = builds.pool()
            #expect(throws: Refusal.self) {
                try pool.lending { (_: borrowing Counted) throws(Refusal) in
                    throw Refusal()
                }
            }
            #expect(pool.lending { $0.number } == 1)
        }

        @Test
        func `a value that cannot be copied is lent`() {
            let pool = Pool.Unbounded { Unique(number: 7) }
            #expect(pool.lending { $0.number } == 7)
            #expect(pool.lending { $0.number } == 7)
        }

        @Test
        func `an unchecked call lends a kept value`() {
            let pool = Builds().pool()
            #expect(unsafe pool.unchecked { $0.number } == 1)
            #expect(unsafe pool.unchecked { $0.number } == 1)
        }

        @Test
        func `an unchecked pool lends a kept value`() {
            let pool = unsafe Pool.Unbounded(unchecked: (), { Counted(Self.shared) })
            #expect(pool.lending { $0.number } == pool.lending { $0.number })
        }

        static let shared = Atomic<Int>(0)

        @Test
        func `the process keeps one pool for each key`() {
            let builds = Atomic<Int>(0)
            for _ in 0..<3 {
                #expect(unsafe Pool.Unbounded.unchecked(First.self, { Counted(builds) }, to: { $0.number }) == 1)
            }
            #expect(unsafe Pool.Unbounded.unchecked(Second.self, { Counted(builds) }, to: { $0.number }) == 2)
        }

        @Test
        func `no two calls hold one value at the same time`() async {
            final class Held: Sendable {
                let callers = Atomic<Int>(0)
            }
            let pool = Pool.Unbounded { Held() }
            let shared = await withTaskGroup(of: Bool.self) { group in
                for _ in 0..<64 {
                    group.addTask {
                        var shared = false
                        for _ in 0..<64 {
                            pool.lending { held in
                                shared = held.callers.add(1, ordering: .relaxed).newValue != 1 || shared
                                held.callers.subtract(1, ordering: .relaxed)
                            }
                        }
                        return shared
                    }
                }
                return await group.contains(true)
            }
            #expect(!shared)
        }
    }
#endif
