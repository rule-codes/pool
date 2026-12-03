extension Pool.Lifecycle {

    /// The state of the waiter an outcome is for: still waiting, or cancelled.
    public enum Waiter: Sendable, Hashable {
        case waiting
        case cancelled
    }
}
