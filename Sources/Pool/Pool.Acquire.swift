public import Effect
public import Ownership

extension Pool {

    public struct Acquire<Resource: ~Copyable> {

        public let scope: Pool.Scope

        @inlinable
        public init(scope: Pool.Scope) {
            self.scope = scope
        }
    }
}

extension Pool.Acquire: Effect.`Protocol` where Resource: ~Copyable {

    public typealias Arguments = Pool.Scope
    public typealias Value = Ownership.Immutable<Resource>
    public typealias Failure = Pool.Error

    public var arguments: Pool.Scope { scope }
}

extension Pool.Acquire: Swift.Sendable where Resource: Swift.Sendable {}
extension Pool.Acquire: Swift.Equatable where Resource: Swift.Equatable {}
extension Pool.Acquire: Swift.Hashable where Resource: Swift.Hashable {}
