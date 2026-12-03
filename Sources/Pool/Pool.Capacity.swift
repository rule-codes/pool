public import Cardinal

extension Pool {

    public struct Capacity: Sendable, Hashable {

        @_spi(Internal)
        public let value: Cardinal

        public init(_ value: Cardinal) throws(Pool.Error) {
            guard value > .zero else { throw .capacity(value) }
            self.value = value
        }
    }
}

extension Pool.Capacity: ExpressibleByIntegerLiteral {

    public init(integerLiteral value: Int) {
        precondition(value > 0, "Capacity literal must be > 0")
        self.value = Cardinal(UInt(value))
    }
}
