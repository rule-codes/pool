#if Concurrency
    public import Array
    public import Async
    public import Async_Lifecycle
    internal import Async_Promise
    public import Async_Waiter
    public import Buffer_Linear
    import Buffer
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    public import Storage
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
            var available: Stack<Slot.Index>.Bounded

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
            var outstanding: Int

            @usableFromInline
            var creating: Int

            @usableFromInline
            var disposing: Int

            @usableFromInline
            init(capacity: Cardinal) {
                self.available = Stack<Slot.Index>.Bounded(capacity: Index<Slot.Index>.Count(_unchecked: capacity))
                self.waiters = Async.Waiter.Queue.Unbounded()
                let slots: Fixed<Slot>
                do throws(Fixed<Slot>.Error) {
                    slots = try Fixed<Slot>(count: Slot.Index.Count(_unchecked: capacity), initializingWith: { Slot(index: $0) })
                } catch {
                    preconditionFailure(
                        "Pool.Bounded slot storage could not be sized for capacity \(capacity): \(error)"
                    )
                }
                self.slots = slots
                self.next = 0
                self.lifecycle = .open
                self.metrics = Pool.Metrics()
                self.outstanding = 0
                self.creating = 0
                self.disposing = 0
            }
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        @usableFromInline
        var isShutdownComplete: Bool {
            lifecycle == .closing
                && outstanding == 0
                && creating == 0
                && disposing == 0
                && waiters.isEmpty
        }

        @usableFromInline
        mutating func checkShutdownComplete() -> Pool.Bounded<Resource>.Effect {
            if isShutdownComplete {
                _ = lifecycle.shutdown.complete()
                return .gate(.open)
            }
            return .none
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        @usableFromInline
        mutating func transition(
            slot index: Pool.Bounded<Resource>.Slot.Index,
            to newState: Pool.Bounded<Resource>.Slot.State
        ) {
            let oldState = slots[index].state

            #if DEBUG
                assertValidTransition(from: oldState, to: newState)
            #endif

            switch oldState {
            case .out: outstanding -= 1
            case .creating: creating -= 1

            case .disposing:
                disposing -= 1
                slots[index].disposal = nil

            case .empty, .available: break
            }

            switch newState {
            case .out: outstanding += 1
            case .creating: creating += 1
            case .disposing: disposing += 1
            case .empty, .available: break
            }

            switch (oldState, newState) {
            case (.available, .out), (.creating, .out):
                metrics.outstanding.current += 1
                metrics.outstanding.peak = max(
                    metrics.outstanding.peak,
                    metrics.outstanding.current
                )

            case (.out, .available), (.out, .disposing):
                metrics.outstanding.current -= 1

            default: break
            }

            switch (oldState, newState) {
            case (.empty, .available), (.creating, .available), (.out, .available):
                metrics.available += 1

            case (.available, .out), (.available, .disposing):
                metrics.available -= 1

            default: break
            }

            slots[index].state = newState
        }

        #if DEBUG
            @usableFromInline
            func assertValidTransition(
                from oldState: Pool.Bounded<Resource>.Slot.State,
                to newState: Pool.Bounded<Resource>.Slot.State
            ) {
                let valid: Bool
                switch (oldState, newState) {

                case (.empty, .creating): valid = true
                case (.empty, .available): valid = true

                case (.creating(let old), .available(let new)) where old == new: valid = true
                case (.creating(let old), .out(let new)) where old == new: valid = true
                case (.creating, .empty): valid = true
                case (.creating(let old), .disposing(let new)) where old == new: valid = true

                case (.available(let old), .out(let new)) where old == new: valid = true
                case (.available(let old), .disposing(let new)) where old == new: valid = true

                case (.out(let old), .available(let new)) where old == new: valid = true
                case (.out(let old), .disposing(let new)) where old == new: valid = true

                case (.disposing, .empty): valid = true

                default: valid = false
                }

                if !valid {
                    assertionFailure("Invalid slot transition: \(oldState) → \(newState)")
                }
            }
        #endif
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        @usableFromInline
        mutating func nextID(scope: Pool.Scope) -> Pool.ID {
            let id = Pool.ID(raw: next, scope: scope)
            next += 1
            return id
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        @inlinable
        mutating func pushAvailable(_ index: Pool.Bounded<Resource>.Slot.Index) {
            do throws(Stack<Pool.Bounded<Resource>.Slot.Index>.Bounded.Error) {
                try available.push(index)
            } catch {
                preconditionFailure(
                    "Pool.Bounded free-list overflow: a slot index was pushed twice (\(error))"
                )
            }
        }

        @inlinable
        mutating func popAvailable() -> Pool.Bounded<Resource>.Slot.Index? {
            available.pop()
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        @usableFromInline
        mutating func keep(
            disposal: Task<Void, Never>,
            at index: Pool.Bounded<Resource>.Slot.Index,
            id: Pool.ID
        ) {
            guard case .disposing(let current) = slots[index].state, current == id else { return }
            slots[index].disposal = disposal
        }

        @usableFromInline
        var disposals: [Task<Void, Never>] {
            var tasks: [Task<Void, Never>] = []
            var position = slots.startIndex
            while position < slots.endIndex {
                if let disposal = slots[position].disposal { tasks.append(disposal) }
                position = slots.index(after: position)
            }
            return tasks
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        @usableFromInline
        func findEmptySlot() -> Pool.Bounded<Resource>.Slot.Index? {
            var position = slots.startIndex
            while position < slots.endIndex {
                let slot = slots[position]
                if case .empty = slot.state { return slot.index }
                position = slots.index(after: position)
            }
            return nil
        }
    }

    extension Pool.Bounded.State where Resource: ~Copyable {

        @usableFromInline
        mutating func addWaiter(_ waiter: consuming Async.Waiter.Entry<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>) {
            waiters.enqueue(waiter)
            metrics.waiters += 1
        }

        @usableFromInline
        mutating func popWaiter() -> Async.Waiter.Entry<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>? {
            guard let waiter = waiters.dequeue() else {
                return nil
            }
            metrics.waiters -= 1
            return waiter
        }

        @usableFromInline
        mutating func dequeueEligibleWaiter(

            // swiftlint:disable:next syntactic_sugar - rule-codes' Array_Primitive::Array, not Swift.Array: `[T]` would change the type
            skipped: inout Array::Array<Async.Waiter.Resumption>
        ) -> Async.Waiter.Entry<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>? {

            var flagged = Async.Waiter.Queue.Drain<Async.Waiter.Queue.Flagged<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>>()
            let entry = waiters.pop(flagged: &flagged)

            let currentLifecycle = lifecycle
            var removedCount = entry != nil ? 1 : 0
            flagged.drain { flaggedEntry in
                removedCount += 1

                let split = flaggedEntry.split()

                let outcome: Pool.Bounded<Resource>.Outcome = Pool.Lifecycle.Precedence.apply(
                    lifecycle: currentLifecycle,
                    waiter: .cancelled,
                    outcome: .failure(.cancelled)
                )

                skipped.append(split.entry.resumption(with: outcome))
            }

            metrics.waiters -= removedCount

            return entry
        }

        @usableFromInline

        // swiftlint:disable:next syntactic_sugar - rule-codes' Array_Primitive::Array, not Swift.Array: `[T]` would change the type
        mutating func reapFlaggedWaiters() -> Array::Array<Async.Waiter.Resumption> {

            var pending = Array::Array<Async.Waiter.Resumption>(initialCapacity: 0)

            let currentLifecycle = lifecycle

            var flagged = Async.Waiter.Queue.Drain<Async.Waiter.Queue.Flagged<Pool.Bounded<Resource>.Outcome, Pool.Bounded<Resource>.Waiter.Metadata>>()
            waiters.reap(into: &flagged)

            var reapedCount = 0
            flagged.drain { flaggedEntry in
                reapedCount += 1

                let split = flaggedEntry.split()

                let outcome: Pool.Bounded<Resource>.Outcome = Pool.Lifecycle.Precedence.apply(
                    lifecycle: currentLifecycle,
                    waiter: .cancelled,
                    outcome: .failure(.cancelled)
                )

                pending.append(split.entry.resumption(with: outcome))
            }

            metrics.waiters -= reapedCount

            return pending
        }

        @usableFromInline

        mutating func fail(
            waitersWith error: Pool.Lifecycle.Error
                // swiftlint:disable:next syntactic_sugar - rule-codes' Array_Primitive::Array, not Swift.Array: `[T]` would change the type
        ) -> Array::Array<Async.Waiter.Resumption> {

            var pending = Array::Array<Async.Waiter.Resumption>(initialCapacity: 0)

            while let waiter = dequeueEligibleWaiter(skipped: &pending) {
                pending.append(waiter.resumption(with: .failure(error)))
            }

            return pending
        }
    }
#endif
