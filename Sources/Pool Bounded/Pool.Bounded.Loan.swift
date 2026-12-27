#if Concurrency

    extension Pool.Bounded where Resource: Sendable & ~Copyable {

        public struct Loan: ~Copyable, Sendable {

            @usableFromInline
            var lease: Lease

            @usableFromInline
            var disposition: Release.Disposition

            @usableFromInline
            init(lease: consuming sending Lease) {
                self.lease = lease
                self.disposition = .reusable
            }

            deinit {
                lease.give(as: disposition)
            }
        }
    }

    extension Pool.Bounded.Loan where Resource: Sendable & ~Copyable {

        public var resource: Resource {
            _read { yield lease.resource }
            _modify { yield &lease.resource }
        }
    }

    extension Pool.Bounded.Loan where Resource: Sendable & ~Copyable {

        public consuming func release() {}

        public consuming func discard() {
            disposition = .invalid
        }
    }
#endif
