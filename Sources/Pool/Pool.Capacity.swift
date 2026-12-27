public import Cardinal

extension Pool {

    public struct Capacity: Sendable, Hashable {

        @_spi(Internal)
        public let value: Cardinal

        public init(_ value: Cardinal) throws(Pool.Error) {
            guard value > .zero, value <= Self.limit else { throw .capacity(value) }
            self.value = value
        }
    }
}

extension Pool.Capacity {

    @_spi(Internal)
    public static var limit: Cardinal { Cardinal(UInt(Int.max) / 256) }
}

extension Pool.Capacity: ExpressibleByIntegerLiteral {

    public init(integerLiteral value: Int) {
        let value = Cardinal(UInt(clamping: value))
        precondition(value > .zero && value <= Self.limit)
        self.value = value
    }
}
