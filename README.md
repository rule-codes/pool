# pool

Use this package when tasks need exclusive, temporary use of a limited number of costly resources, such as connections or handles, including ~Copyable and non-Sendable ones.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/pool", branch: "main")`
- `.product(name: "Pool Bounded", package: "pool")`
- `.product(name: "Pool", package: "pool")`
- `.product(name: "Pool Unbounded", package: "pool")`, which needs `traits: ["Unbounded"]` on the `.package` line

Module `Async` here has the same name as the one of vapor/core; to use both, write:

`.product(name: "Async", package: "core", moduleAliases: ["Async": "VaporAsync"])`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Pool Bounded` (library)
- `Pool` (library)
- `Pool Unbounded` (library)

## Traits

- `Concurrency`
- `Unbounded`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Pool

- `Pool` (enum)
- `Pool.Acquire` (struct)
- `Pool.Acquire.Arguments` (typealias)
- `Pool.Acquire.Failure` (typealias)
- `Pool.Acquire.Value` (typealias)
- `Pool.Capacity` (struct)
- `Pool.Error` (enum)
- `Pool.ID` (struct)
- `Pool.ID.RawValue` (typealias)
- `Pool.Lifecycle` (enum)
- `Pool.Lifecycle.Error` (enum)
- `Pool.Metrics` (struct)
- `Pool.Metrics.Outstanding` (struct)
- `Pool.Release` (struct)
- `Pool.Release.Arguments` (typealias)
- `Pool.Release.Failure` (typealias)
- `Pool.Release.Value` (typealias)
- `Pool.Scope` (struct)
- `Pool.Scope.RawValue` (typealias)

### Pool_Bounded

- `Pool.Bounded` (class)
- `Pool.Bounded.Acquire` (struct)
- `Pool.Bounded.Disposition` (enum)
- `Pool.Bounded.Fill` (struct)
- `Pool.Bounded.Fill.Error` (enum)
- `Pool.Bounded.Loan` (struct)
- `Pool.Bounded.Shutdown` (struct)
- `Pool.Lifecycle.Precedence` (enum)
- `Pool.Lifecycle.Waiter` (enum)

### Pool_Unbounded

- `Pool.Unbounded` (class)
