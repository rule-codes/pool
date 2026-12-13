#if Concurrency

    extension Pool.Bounded where Resource: ~Copyable {

        public struct Loan: ~Copyable {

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

    extension Pool.Bounded.Loan: Sendable where Resource: Sendable & ~Copyable {}

    extension Pool.Bounded.Loan where Resource: Sendable & ~Copyable {

        public var resource: Resource {
            _read { yield lease.resource }
            _modify { yield &lease.resource }
        }
    }

    extension Pool.Bounded.Loan where Resource: ~Copyable {

        public consuming func release() {}

        public consuming func discard() {
            disposition = .invalid
        }
    }
#endif
