public import Async

extension Pool {

    public enum Lifecycle {}
}

extension Pool.Lifecycle {

    public typealias State = Async.Lifecycle.State
}
