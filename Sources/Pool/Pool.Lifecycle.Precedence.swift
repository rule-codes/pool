public import Async

extension Pool.Lifecycle {

    public enum Precedence {}
}

extension Pool.Lifecycle.Precedence {

    @inlinable
    public static func apply<Success>(
        lifecycle: Async.Lifecycle.State,
        waiter: Pool.Lifecycle.Waiter,
        outcome: Result<Success, Pool.Lifecycle.Error>
    ) -> Result<Success, Pool.Lifecycle.Error> {
        Async.Precedence.resolve(
            shutdown: !lifecycle.isOpen,
            cancelled: waiter == .cancelled,
            timedOut: false,
            success: outcome,
            onShutdown: .failure(.shutdown),
            onCancelled: .failure(.cancelled),
            onTimeout: .failure(.cancelled)
        )
    }
}
