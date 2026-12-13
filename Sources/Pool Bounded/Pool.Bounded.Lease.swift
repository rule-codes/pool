#if Concurrency

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        struct Lease: ~Copyable {

            @usableFromInline
            var resource: Resource

            @usableFromInline
            let pool: Pool.Bounded<Resource>

            @usableFromInline
            let slot: Slot.Index

            @usableFromInline
            let id: Pool.ID

            @usableFromInline
            init(
                resource: consuming sending Resource,
                pool: Pool.Bounded<Resource>,
                slot: Slot.Index,
                id: Pool.ID
            ) {
                self.resource = resource
                self.pool = pool
                self.slot = slot
                self.id = id
            }
        }
    }

    extension Pool.Bounded.Lease: Sendable where Resource: Sendable & ~Copyable {}

    extension Pool.Bounded.Lease where Resource: ~Copyable {

        @usableFromInline
        consuming func give(as disposition: Pool.Bounded<Resource>.Release.Disposition) {
            let pool = pool
            let slot = slot
            // SAFETY: the lease owned the resource alone, so nothing else refers to it when it leaves.
            nonisolated(unsafe) let resource = resource
            guard unsafe pool.give(resource, from: slot, id: id, as: disposition) else { return }
            // swift-linter:disable:next discarded task
            // REASON: a give-back cannot await, so the destruction of a resource that is not reusable runs in a task of its own; shutdown waits for it.
            Task { await pool.dispose(parkedAt: slot) }
        }

        @usableFromInline
        nonisolated(nonsending) consuming func settle(
            as disposition: Pool.Bounded<Resource>.Release.Disposition
        ) async -> Pool.Lifecycle.Error? {
            let pool = pool
            // SAFETY: the lease owned the resource alone, so nothing else refers to it when it leaves.
            nonisolated(unsafe) let resource = resource
            return unsafe await pool.release(resource, from: slot, id: id, as: disposition)
        }
    }
#endif
