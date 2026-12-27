#if Concurrency

    extension Pool.Bounded where Resource: ~Copyable {

        @usableFromInline
        struct Lease: ~Copyable {

            @usableFromInline
            var resource: Resource

            @usableFromInline
            let pool: Pool.Bounded<Resource>

            @usableFromInline
            let grant: Grant

            @usableFromInline
            init(
                resource: consuming sending Resource,
                pool: Pool.Bounded<Resource>,
                grant: Grant
            ) {
                self.resource = resource
                self.pool = pool
                self.grant = grant
            }
        }
    }

    extension Pool.Bounded.Lease: Sendable where Resource: Sendable & ~Copyable {}

    extension Pool.Bounded.Lease where Resource: Sendable & ~Copyable {

        @usableFromInline
        consuming func give(as disposition: Pool.Bounded<Resource>.Release.Disposition) {
            let pool = pool
            let grant = grant
            guard pool.give(resource, to: grant, as: disposition) else { return }
            pool.keep(disposal: Task { await pool.dispose(grant) }, of: grant)
        }
    }
#endif
