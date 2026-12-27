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
    internal import Collection

    internal import Synchronization
    internal import Buffer
    internal import Buffer_Linear
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    internal import Storage
    internal import Store
    internal import Fixed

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

            switch drain() {
            case .alreadyShuttingDown:
                await pool.shutdownGate.wait()
                return

            case .drain(let slotsToDrain, let resumptions):

                pool.perform(.waiter(.batch(resumptions)))

                for (slotIndex, _) in slotsToDrain {

                    let entryIndex = slotIndex.retag(Pool.Bounded<Resource>.Entry.self)
                    let entry = pool.entries.underlying[entryIndex]
                    let resource = entry.take(__unchecked: ())

                    await pool.destructor(resource)

                    let effect: Pool.Bounded<Resource>.Effect = pool._state.withLock { state in
                        state.transition(slot: slotIndex, to: .empty)
                        state.metrics.closed += 1
                        return state.checkShutdownComplete()
                    }
                    pool.perform(effect)
                }

                if slotsToDrain.isEmpty {
                    let effect: Pool.Bounded<Resource>.Effect = pool._state.withLock { state in
                        state.checkShutdownComplete()
                    }
                    pool.perform(effect)
                }

                let disposals = pool._state.withLock { state in state.disposals }
                for disposal in disposals {
                    await disposal.value
                }

                await pool.shutdownGate.wait()
            }
        }
    }

    extension Pool.Bounded.Shutdown where Resource: ~Copyable {

        @discardableResult
        public func begin() -> Task<Void, Never> {
            switch drain() {
            case .alreadyShuttingDown:
                break

            case .drain(let slots, let resumptions):
                pool.perform(.waiter(.batch(resumptions)))

                for (slot, id) in slots {
                    pool.keep(disposal: Task { [pool] in await pool.dispose(parkedAt: slot) }, at: slot, id: id)
                }

                if slots.isEmpty {
                    let effect: Pool.Bounded<Resource>.Effect = pool._state.withLock { state in
                        state.checkShutdownComplete()
                    }
                    pool.perform(effect)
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

                var slotsToDrain: [(Pool.Bounded<Resource>.Slot.Index, Pool.ID)] = []
                while let slotIndex = state.popAvailable() {
                    guard case .available(let id) = state.slots[slotIndex].state else {
                        continue
                    }

                    state.transition(slot: slotIndex, to: .disposing(id))
                    slotsToDrain.append((slotIndex, id))
                }

                var resumptions = Array::Array<Async.Waiter.Resumption>(initialCapacity: 0)
                state.waiters.drain { entry in
                    resumptions.append(entry.resumption(with: .failure(.shutdown)))
                }
                state.metrics.waiters = 0

                return .drain(slotsToDrain, resumptions: resumptions)
            }
        }
    }
#endif
