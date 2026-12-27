#if Concurrency
    import Async
    internal import Async_Lifecycle
    public import Async_Waiter
    internal import Array
    public import Lock
    public import Async_Promise
    internal import Ownership
    @_spi(Internal) internal import Pool

    internal import Synchronization
    internal import Buffer
    internal import Buffer_Linear
    internal import Buffer_Ring
    internal import Memory
    internal import Buffer_Sharing
    internal import Storage
    internal import Store
    internal import Queue

    extension Pool {

        public final class Bounded<Resource: ~Copyable>: Sendable {

            // SAFETY: acquire, release and a cancellation handler, which is synchronous, change the slots and the waiters, so an actor cannot hold the pool; the slots and the queue of waiters change together, which an atomic cannot do.
            @usableFromInline
            let _state: Lock<State>

            @usableFromInline
            let shutdownGate: Async.Gate

            @usableFromInline
            let scope: Pool.Scope

            @usableFromInline
            let policy: Policy

            @usableFromInline
            let _check: (@Sendable (inout Resource) -> Bool)?

            #if DEBUG

                // SAFETY: a test installs this hook from its own task while the pool calls it from any thread; a closure does not fit an atomic, and the hook exists only in a debug build.
                let enqueue = Lock<(@Sendable () -> Void)?>(nil)
            #endif

            public init(
                capacity: Pool.Capacity,
                check: (@Sendable (inout Resource) -> Bool)? = nil,
                destroy: @escaping @Sendable (consuming Resource) async -> Void
            ) {
                self._state = Lock(State(capacity: capacity.value))
                self.shutdownGate = Async.Gate()
                self.scope = Pool.Scope()
                self.policy = .eager(destroy)
                self._check = check
            }

            public init(
                capacity: Pool.Capacity,
                check: (@Sendable (inout Resource) -> Bool)? = nil,
                create:
                    @escaping @Sendable () async throws(Pool.Lifecycle.Error) -> sending Resource,
                destroy: @escaping @Sendable (consuming Resource) async -> Void
            ) {
                self._state = Lock(State(capacity: capacity.value))
                self.shutdownGate = Async.Gate()
                self.scope = Pool.Scope()
                self.policy = .lazy(Creation(create: create, destroy: destroy))
                self._check = check
            }

            deinit {
                let grants = _state.withLock { state in state.drain() }
                guard !grants.isEmpty else { return }
                let destructor = destructor
                Task {
                    for grant in grants { await destructor(grant.take()) }
                }
            }
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        public var metrics: Pool.Metrics {
            _state.withLock { state in
                var metrics = state.metrics
                metrics.waiters = Int(clamping: state.waiters.count)
                return metrics
            }
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        @inline(always)
        func perform(_ effect: consuming Effect) {
            switch effect {
            case .none:
                return

            case .gate(.open):
                _ = shutdownGate.open()

            case .waiter(.resume(let resumption)):
                resumption.resume()

            case .waiter(.batch(var resumptions)):
                resumptions.drain { $0.resume() }
            }
        }

        func finish() {
            let effect = _state.withLock { state in state.checkShutdownComplete() }
            perform(effect)
        }

        func accepts(_ resource: inout Resource) -> Bool {
            guard let check = _check else { return true }
            return check(&resource)
        }

        func outcome(of error: Pool.Lifecycle.Error) -> Pool.Lifecycle.Error {
            _state.withLock { state in state.lifecycle.isOpen ? error : .shutdown }
        }
    }

#endif

#if Concurrency

    extension Pool.Bounded where Resource: ~Copyable {

        func lend() -> Grant? {
            _state.withLock { state in state.lend() }
        }

        @usableFromInline
        func acquireSlot(
            expiry: (@Sendable () async -> Bool)? = nil
        ) async throws(Pool.Lifecycle.Error) -> Grant {
            let action: Acquire.Action = _state.withLock { state in
                guard state.lifecycle.isOpen else { return .shutdown }
                if case .lazy(let creation) = policy, let grant = state.reserve(scope: scope) {
                    return .create(grant, creation)
                }
                return .suspend
            }

            switch action {
            case .shutdown:
                throw .shutdown

            case .create(let grant, let creation):
                try await fulfil(grant, with: creation)
                return grant

            case .suspend:
                return try await suspendForSlot(expiry: expiry)
            }
        }

        func create(for grant: Grant, with creation: Creation) async throws(Pool.Lifecycle.Error) -> sending Resource {
            do throws(Pool.Lifecycle.Error) {
                return try await creation.create()
            } catch {
                vacate(grant, failingWaitersWith: error)
                throw error
            }
        }

        func fulfil(_ grant: Grant, with creation: Creation) async throws(Pool.Lifecycle.Error) {
            var resource: Resource
            do throws(Pool.Lifecycle.Error) {
                resource = try await create(for: grant, with: creation)
            } catch {
                throw outcome(of: error)
            }
            guard accepts(&resource) else {
                await reject(resource, for: grant)
                await complete(disposalOf: grant)
                throw outcome(of: .creationFailed)
            }
            grant.park(resource)

            let isLent = _state.withLock { state in
                guard state.lifecycle.isOpen else {
                    state.transition(slot: grant.slot, to: .disposing(grant.id))
                    return false
                }
                state.lend(grant)
                state.metrics.created += 1
                return true
            }
            guard isLent else {
                await dispose(grant)
                throw .shutdown
            }
        }

        func replace(_ grant: Grant, with creation: Creation) async {
            var resource: Resource
            do throws(Pool.Lifecycle.Error) {
                resource = try await create(for: grant, with: creation)
            } catch {
                return
            }
            guard accepts(&resource) else {
                await reject(resource, for: grant)
                vacate(grant, failingWaitersWith: .creationFailed)
                return
            }
            _ = await place(resource, in: grant)
        }

        func place(_ resource: consuming sending Resource, in grant: Grant) async -> Bool {
            grant.park(resource)
            let offer = _state.withLock { state in
                if state.lifecycle.isOpen {
                    switch policy {
                    case .eager: state.metrics.fills += 1
                    case .lazy: state.metrics.created += 1
                    }
                }
                return state.offer(grant)
            }
            guard deliver(offer) else {
                await dispose(grant)
                return false
            }
            return true
        }

        func reject(_ resource: consuming sending Resource, for grant: Grant) async {
            _state.withLock { state in state.transition(slot: grant.slot, to: .disposing(grant.id)) }
            await destructor(resource)
        }

        func vacate(_ grant: Grant, failingWaitersWith error: Pool.Lifecycle.Error) {
            let pending = _state.withLock { state in
                state.transition(slot: grant.slot, to: .empty)
                return state.fail(waitersWith: error)
            }
            perform(.waiter(.batch(pending)))
            finish()
        }

        @usableFromInline
        func suspendForSlot(
            expiry: (@Sendable () async -> Bool)? = nil
        ) async throws(Pool.Lifecycle.Error) -> Grant {
            let flag = Async.Waiter.Flag()
            var timer: Task<Void, Never>?

            let outcome: Outcome = await withTaskCancellationHandler {
                await withCheckedContinuation { continuation in

                    let immediate: Async.Waiter.Resumption? = _state.withLock { state in
                        let waiter = Async.Waiter.Entry<Outcome, Waiter.Metadata>(
                            continuation: Async.Continuation(continuation),
                            flag: flag,
                            metadata: Waiter.Metadata()
                        )

                        guard state.lifecycle.isOpen else {
                            return waiter.resumption(with: .failure(.shutdown))
                        }

                        guard !flag.cancelled else {
                            return waiter.resumption(with: .failure(.cancelled))
                        }

                        if let grant = state.lend() {
                            return waiter.resumption(with: .success(grant))
                        }

                        if case .lazy = policy, let grant = state.reserve(scope: scope) {
                            return waiter.resumption(with: .success(grant))
                        }

                        state.enqueue(waiter)
                        return nil
                    }

                    switch consume immediate {
                    case .some(let resumption):
                        perform(.waiter(.resume(resumption)))

                    case .none:
                        timer = expiry.map { expiry in
                            Task {
                                if await expiry(), flag.timeout() {
                                    self.pumpWaiters()
                                }
                            }
                        }
                        #if DEBUG
                            let enqueue = self.enqueue.withLock { $0 }
                            enqueue?()
                        #endif
                    }
                }
            } onCancel: {

                if flag.cancel() {
                    self.pumpWaiters()
                }
            }
            timer?.cancel()

            let grant: Grant
            switch outcome {
            case .success(let lent): grant = lent
            case .failure(let error): throw error
            }
            if case .lazy(let creation) = policy, grant.isVacant {
                try await fulfil(grant, with: creation)
            }
            return grant
        }
    }
#endif

#if Concurrency

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        func release(
            _ resource: consuming sending Resource,
            to grant: Grant,
            as disposition: Release.Disposition
        ) async -> Pool.Lifecycle.Error? {
            guard give(resource, to: grant, as: disposition) else {
                return nil
            }
            await dispose(grant)
            return _state.withLock { state in
                state.lifecycle.isOpen ? nil : .shutdown
            }
        }

        @usableFromInline
        func give(
            _ resource: consuming sending Resource,
            to grant: Grant,
            as disposition: Release.Disposition
        ) -> Bool {
            var resource = resource
            let isReusable =
                switch disposition {
                case .reusable: accepts(&resource)
                case .invalid: false
                }
            grant.park(resource)

            let offer: Offer = _state.withLock { state in
                state.metrics.releases += 1
                guard isReusable else {
                    state.transition(slot: grant.slot, to: .disposing(grant.id))
                    return .dispose
                }
                return state.offer(grant)
            }
            return !deliver(offer)
        }

        func deliver(_ offer: consuming Offer) -> Bool {
            switch consume offer {
            case .handOff(let resumption, let skipped):
                perform(.waiter(.batch(skipped)))
                perform(.waiter(.resume(resumption)))
                return true

            case .idle(let skipped):
                if let skipped {
                    perform(.waiter(.batch(skipped)))
                }
                return true

            case .dispose:
                return false
            }
        }

        @usableFromInline
        func keep(disposal: Task<Void, Never>, of grant: Grant) {
            _state.withLock { state in state.keep(disposal, of: grant) }
        }

        @usableFromInline
        func dispose(_ grant: Grant) async {
            await destructor(grant.take())
            await complete(disposalOf: grant)
        }

        func complete(disposalOf grant: Grant) async {
            let replacement: (Grant, Creation)? = _state.withLock { state in
                state.transition(slot: grant.slot, to: .empty)
                guard state.lifecycle.isOpen,
                    case .lazy(let creation) = policy,
                    !state.waiters.isEmpty
                else {
                    return nil
                }
                return state.reserve(scope: scope).map { ($0, creation) }
            }
            finish()

            if let (grant, creation) = replacement {
                await replace(grant, with: creation)
            }
        }
    }

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        func pumpWaiters() {
            let pending = _state.withLock { state in state.reap() }
            perform(.waiter(.batch(pending)))
        }
    }
#endif

#if Concurrency
    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        typealias Destructor = @Sendable (consuming Resource) async -> Void
    }

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        var destructor: @Sendable (consuming Resource) async -> Void {
            switch policy {
            case .eager(let d): return d

            case .lazy(let c): return c.destroy
            }
        }
    }
#endif

#if Concurrency
    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        typealias Entry = Ownership.Slot<Resource>
    }
#endif
