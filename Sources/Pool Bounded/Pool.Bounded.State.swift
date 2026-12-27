#if Concurrency
    public import Array
    public import Async
    public import Async_Lifecycle
    internal import Async_Promise
    public import Async_Waiter
    internal import Buffer_Linear
    import Buffer
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    internal import Storage
    import Store
    internal import Space
    public import Fixed
    internal import Index
    internal import Ordinal
    internal import Iterator
    @_spi(Internal) internal import Pool
    public import Queue
    public import Stack

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        struct State: ~Copyable {

            @usableFromInline
            var idle: Stack<Grant>

            @usableFromInline
            var waiters: Async.Waiter.Queue.Unbounded<Outcome, Waiter.Metadata>

            @usableFromInline
            var slots: Fixed<Slot>

            @usableFromInline
            var next: UInt64

            @usableFromInline
            var lifecycle: Async.Lifecycle.State

            @usableFromInline
            var metrics: Pool.Metrics

            @usableFromInline
            var creating: Int

            @usableFromInline
            var disposing: Int

            @usableFromInline
            init(capacity: Cardinal) {
                self.idle = Stack<Grant>(minimumCapacity: Index<Grant>.Count(_unchecked: capacity))
                self.waiters = Async.Waiter.Queue.Unbounded()
                let slots: Fixed<Slot>
                do throws(Fixed<Slot>.Error) {
                    slots = try Fixed<Slot>(count: Slot.Index.Count(_unchecked: capacity), initializingWith: { _ in Slot() })
                } catch {
                    preconditionFailure()
                }
                self.slots = slots
                self.next = 0
                self.lifecycle = .open
                self.metrics = Pool.Metrics()
                self.creating = 0
                self.disposing = 0
            }
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        var isShutdownComplete: Bool {
            lifecycle == .closing
                && metrics.outstanding.current == 0
                && creating == 0
                && disposing == 0
        }

        mutating func checkShutdownComplete() -> Pool.Bounded<Resource>.Effect {
            if isShutdownComplete {
                _ = lifecycle.shutdown.complete()
                return .gate(.open)
            }
            return .none
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        mutating func transition(
            slot index: Pool.Bounded<Resource>.Slot.Index,
            to new: Pool.Bounded<Resource>.Slot.State
        ) {
            switch slots.modify(at: index, { $0.move(to: new) }) {
            case .empty, nil: break
            case .creating: creating -= 1
            case .available: metrics.available -= 1
            case .out: metrics.outstanding.current -= 1

            case .disposing:
                disposing -= 1
                metrics.closed += 1
            }

            switch new {
            case .empty: break
            case .creating: creating += 1
            case .available: metrics.available += 1

            case .out:
                metrics.outstanding.current += 1
                metrics.outstanding.peak = max(metrics.outstanding.peak, metrics.outstanding.current)

            case .disposing: disposing += 1
            }
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        mutating func lend() -> Pool.Bounded<Resource>.Grant? {
            guard let grant = idle.pop() else { return nil }
            lend(grant)
            return grant
        }

        mutating func lend(_ grant: Pool.Bounded<Resource>.Grant) {
            transition(slot: grant.slot, to: .out(grant.id))
            metrics.acquisitions += 1
        }

        mutating func reserve(scope: Pool.Scope) -> Pool.Bounded<Resource>.Grant? {
            var position = slots.startIndex
            while let slot = slots.element(at: position) {
                if case .empty = slot.state {
                    let id = Pool.ID(raw: next, scope: scope)
                    next += 1
                    transition(slot: position, to: .creating(id))
                    return Pool.Bounded<Resource>.Grant(slot: position, id: id, entry: slot.entry)
                }
                position = slots.index(after: position)
            }
            return nil
        }

        mutating func offer(_ grant: Pool.Bounded<Resource>.Grant) -> Pool.Bounded<Resource>.Offer {
            guard lifecycle.isOpen else {
                transition(slot: grant.slot, to: .disposing(grant.id))
                return .dispose
            }
            guard !waiters.isEmpty else {
                settle(grant)
                return .idle(skipped: nil)
            }
            var skipped = Pool.Bounded<Resource>.Pending(initialCapacity: 0)
            guard let waiter = dequeue(skipped: &skipped) else {
                settle(grant)
                return .idle(skipped: skipped)
            }
            lend(grant)
            return .handOff(waiter.resumption(with: .success(grant)), skipped: skipped)
        }

        private mutating func settle(_ grant: Pool.Bounded<Resource>.Grant) {
            transition(slot: grant.slot, to: .available(grant.id))
            idle.push(grant)
        }

        mutating func drain() -> [Pool.Bounded<Resource>.Grant] {
            var grants: [Pool.Bounded<Resource>.Grant] = []
            grants.reserveCapacity(metrics.available)
            while let grant = idle.pop() {
                transition(slot: grant.slot, to: .disposing(grant.id))
                grants.append(grant)
            }
            return grants
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        mutating func keep(_ disposal: Task<Void, Never>, of grant: Pool.Bounded<Resource>.Grant) {
            _ = slots.modify(at: grant.slot) { $0.keep(disposal, for: grant.id) }
        }

        var disposals: [Task<Void, Never>] {
            var tasks: [Task<Void, Never>] = []
            var position = slots.startIndex
            while let slot = slots.element(at: position) {
                if let disposal = slot.disposal { tasks.append(disposal) }
                position = slots.index(after: position)
            }
            return tasks
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        private typealias Flagged = Async.Waiter.Queue.Flagged<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>

        mutating func enqueue(
            _ waiter: consuming Async.Waiter.Entry<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>
        ) {
            waiters.enqueue(waiter)
        }

        mutating func dequeue(
            skipped: inout Pool.Bounded<Resource>.Pending
        ) -> Async.Waiter.Entry<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>? {
            var flagged = Async.Waiter.Queue.Drain<Flagged>()
            let entry = waiters.pop(flagged: &flagged)
            resolve(&flagged, into: &skipped)
            return entry
        }

        mutating func reap() -> Pool.Bounded<Resource>.Pending {
            var pending = Pool.Bounded<Resource>.Pending(initialCapacity: 0)
            var flagged = Async.Waiter.Queue.Drain<Flagged>()
            waiters.reap(into: &flagged)
            resolve(&flagged, into: &pending)
            return pending
        }

        private func resolve(
            _ flagged: inout Async.Waiter.Queue.Drain<Flagged>,
            into pending: inout Pool.Bounded<Resource>.Pending
        ) {
            let lifecycle = lifecycle
            flagged.drain { waiter in
                pending.append(
                    waiter.resumption { reason in
                        Pool.Lifecycle.Precedence.apply(lifecycle: lifecycle, reason: reason)
                    }
                )
            }
        }

        mutating func fail(waitersWith error: Pool.Lifecycle.Error) -> Pool.Bounded<Resource>.Pending {
            var pending = Pool.Bounded<Resource>.Pending(initialCapacity: 0)
            while let waiter = dequeue(skipped: &pending) {
                pending.append(waiter.resumption(with: .failure(error)))
            }
            return pending
        }
    }
#endif
