public import Async_Lifecycle

extension Async.Lifecycle.State {

    @inlinable
    public var isAccepting: Bool {
        isOpen
    }
}
