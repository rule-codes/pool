public import Async_Lifecycle
public import Async_Precedence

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
        var conditions: Async.Precedence.Condition = []
        if !lifecycle.isOpen { conditions.insert(.shutDown) }
        if waiter == .cancelled { conditions.insert(.cancelled) }
        return Async.Precedence.resolve(
            conditions,
            success: outcome,
            onShutdown: .failure(.shutdown),
            onCancelled: .failure(.cancelled),
            onTimeout: .failure(.cancelled)
        )
    }
}
