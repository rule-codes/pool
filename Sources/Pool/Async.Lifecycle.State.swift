public import Async

extension Async.Lifecycle.State {

    @inlinable
    public var isAccepting: Bool {
        isOpen
    }
}
