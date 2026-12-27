#if Concurrency

    internal import Array
    internal import Lock
    internal import Async
    internal import Async_Lifecycle
    internal import Async_Promise
    internal import Async_Waiter
    internal import Space
    internal import Ownership
    internal import Queue

    internal import Synchronization
    internal import Buffer
    internal import Buffer_Linear
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    internal import Storage
    internal import Store

    extension Pool.Bounded where Resource: ~Copyable {

        public var shutdown: Shutdown {
            Shutdown(pool: self)
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        public struct Shutdown: Sendable {
            @usableFromInline
            let pool: Pool.Bounded<Resource>

            @usableFromInline
            init(pool: Pool.Bounded<Resource>) {
                self.pool = pool
            }
        }
    }

    extension Pool.Bounded.Shutdown where Resource: ~Copyable {

        nonisolated(nonsending)
            public func callAsFunction() async
        {

            guard case .drain(let grants, let resumptions, let effect) = drain() else {
                await pool.shutdownGate.wait()
                return
            }
            pool.perform(.waiter(.batch(resumptions)))
            pool.perform(effect)
            for grant in grants { await pool.dispose(grant) }

            let disposals = pool._state.withLock { state in state.disposals }
            for disposal in disposals {
                await disposal.value
            }
            await pool.shutdownGate.wait()
        }
    }

    extension Pool.Bounded.Shutdown where Resource: ~Copyable {

        @discardableResult
        public func begin() -> Task<Void, Never> {
            if case .drain(let grants, let resumptions, let effect) = drain() {
                pool.perform(.waiter(.batch(resumptions)))
                pool.perform(effect)
                for grant in grants {
                    pool.keep(disposal: Task { [pool, grant] in await pool.dispose(grant) }, of: grant)
                }
            }
            let disposals = pool._state.withLock { state in state.disposals }
            return Task {
                for disposal in disposals {
                    await disposal.value
                }
            }
        }

        private func drain() -> Drain {
            pool._state.withLock { state in
                guard state.lifecycle.shutdown.begin() else {
                    return .alreadyShuttingDown
                }
                let grants = state.drain()
                let resumptions = state.fail(waitersWith: .shutdown)
                return .drain(grants, resumptions: resumptions, effect: state.checkShutdownComplete())
            }
        }
    }
#endif
