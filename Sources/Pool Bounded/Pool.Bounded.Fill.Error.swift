#if Concurrency

    extension Pool.Bounded.Fill where Resource: ~Copyable {

        public enum Error: Swift::Error, Equatable {

            case notEager

            case shutdown

            case full

            case invalid
        }
    }
#endif
