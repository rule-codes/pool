public import Cardinal

extension Pool {

    public enum Error: Swift::Error, Equatable {

        case capacity(Cardinal)

        case exhausted

        case scope(Pool.Scope)

        case id(Pool.ID)
    }
}

extension Pool.Error: Swift.Hashable {}
