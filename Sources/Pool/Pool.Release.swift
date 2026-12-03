public import Effect
internal import Ownership

extension Pool {

    public struct Release<Resource: ~Copyable> {

        public let id: Pool.ID

        @inlinable
        public init(id: Pool.ID) {
            self.id = id
        }
    }
}

extension Pool.Release: Effect.`Protocol` where Resource: ~Copyable {

    public typealias Arguments = Pool.ID
    public typealias Value = Void
    public typealias Failure = Never

    public var arguments: Pool.ID { id }
}
