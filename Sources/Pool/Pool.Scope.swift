internal import Async
public import Space

import Synchronization

private let _scopeCounter = Atomic<UInt>(0)

extension Pool {

    public struct Scope: Sendable, Hashable {
        @usableFromInline
        let value: RawValue

        @_spi(Internal)
        public init() {
            let previous = _scopeCounter.wrappingAdd(1, ordering: .relaxed).oldValue
            self.value = RawValue(_unchecked: UInt64(previous))
        }
    }
}

extension Pool.Scope {

    public typealias RawValue = Tagged<Self, UInt64>
}
