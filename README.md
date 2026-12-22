# pool

Use this package when tasks need exclusive, temporary use of a limited number of costly resources, such as connections or handles, including ~Copyable and non-Sendable ones.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/pool", branch: "main")`
- `.product(name: "Pool Bounded", package: "pool")`
- `.product(name: "Pool", package: "pool")`

## Products

- `Pool Bounded` (library)
- `Pool` (library)

## Traits

- `Concurrency`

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
- `Pool.Lifecycle.Precedence` (enum)
- `Pool.Lifecycle.Waiter` (enum)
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
