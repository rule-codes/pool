extension Pool.Lifecycle {

    public enum Error: Swift::Error, Equatable {

        case shutdown

        case cancelled

        case creationFailed

        case timeout
    }
}
