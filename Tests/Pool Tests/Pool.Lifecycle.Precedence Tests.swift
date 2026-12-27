#if Concurrency
    import Async_Waiter
    import Pool
    import Pool_Bounded
    import Testing

    enum `Pool.Lifecycle.Precedence Tests` {}

    extension `Pool.Lifecycle.Precedence Tests` {
        @Suite
        struct Test {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Pool.Lifecycle.Precedence Tests`.Test.Unit {
        @Test
        func `success passes through when no flags set`() {
            let result = Pool.Lifecycle.Precedence.apply(
                lifecycle: .open,
                waiter: .waiting,
                outcome: Result<Int, Pool.Lifecycle.Error>.success(42)
            )

            #expect(result == .success(42))
        }

        @Test
        func `shutdown dominates success`() {
            let result = Pool.Lifecycle.Precedence.apply(
                lifecycle: .closing,
                waiter: .waiting,
                outcome: Result<Int, Pool.Lifecycle.Error>.success(42)
            )

            #expect(result == .failure(.shutdown))
        }

        @Test
        func `shutdown dominates cancellation`() {
            let result = Pool.Lifecycle.Precedence.apply(
                lifecycle: .closing,
                waiter: .cancelled,
                outcome: Result<Int, Pool.Lifecycle.Error>.success(42)
            )

            #expect(result == .failure(.shutdown))
        }

        @Test
        func `cancellation dominates success`() {
            let result = Pool.Lifecycle.Precedence.apply(
                lifecycle: .open,
                waiter: .cancelled,
                outcome: Result<Int, Pool.Lifecycle.Error>.success(42)
            )

            #expect(result == .failure(.cancelled))
        }

        @Test
        func `failure passes through when no flags set`() {
            let result = Pool.Lifecycle.Precedence.apply(
                lifecycle: .open,
                waiter: .waiting,
                outcome: Result<Int, Pool.Lifecycle.Error>.failure(.creationFailed)
            )

            #expect(result == .failure(.creationFailed))
        }
    }

    extension `Pool.Lifecycle.Precedence Tests`.Test.Unit {
        @Test
        func `the reason a wait ended is its error while the pool is open`() {
            let cancelled: Result<Int, Pool.Lifecycle.Error> = Pool.Lifecycle.Precedence.apply(lifecycle: .open, reason: .cancelled)
            let timedOut: Result<Int, Pool.Lifecycle.Error> = Pool.Lifecycle.Precedence.apply(lifecycle: .open, reason: .timedOut)
            #expect(cancelled == .failure(.cancelled))
            #expect(timedOut == .failure(.timeout))
        }

        @Test
        func `shutdown dominates the reason a wait ended`() {
            let cancelled: Result<Int, Pool.Lifecycle.Error> = Pool.Lifecycle.Precedence.apply(lifecycle: .closing, reason: .cancelled)
            let timedOut: Result<Int, Pool.Lifecycle.Error> = Pool.Lifecycle.Precedence.apply(lifecycle: .closed, reason: .timedOut)
            #expect(cancelled == .failure(.shutdown))
            #expect(timedOut == .failure(.shutdown))
        }
    }

    extension `Pool.Lifecycle.Precedence Tests`.Test.`Edge Case` {
        @Test
        func `all flags set returns shutdown`() {
            let result = Pool.Lifecycle.Precedence.apply(
                lifecycle: .closing,
                waiter: .cancelled,
                outcome: Result<Int, Pool.Lifecycle.Error>.success(42)
            )

            #expect(result == .failure(.shutdown))
        }
    }
#endif
