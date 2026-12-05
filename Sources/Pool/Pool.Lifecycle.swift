public import Async_Lifecycle

extension Pool {

    public enum Lifecycle {}
}

extension Pool.Lifecycle {

    @available(*, deprecated, renamed: "Async.Lifecycle.State")
    public typealias State = Async.Lifecycle.State
}
