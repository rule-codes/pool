public import Async

extension Pool.Lifecycle.State {

    @inlinable
    public var isAccepting: Bool {
        isOpen
    }
}
