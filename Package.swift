// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "pool",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [

        .library(
            name: "Pool Bounded",
            targets: ["Pool Bounded"]
        ),

        .library(
            name: "Pool",
            targets: ["Pool"]
        ),

        .library(
            name: "Pool Unbounded",
            targets: ["Pool Unbounded"]
        ),
    ],
    traits: [
        .trait(
            name: "Concurrency",
            description: "Enable asynchronous bounded resource pooling."
        ),
        .trait(
            name: "Unbounded",
            description: "Enable synchronous, unbounded lending of values."
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/async",
            branch: "main",
            traits: [.trait(name: "Waiter", condition: .when(traits: ["Concurrency"]))]
        ),
        .package(
            url: "https://github.com/rule-codes/queue",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/stack",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/array",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/fixed",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/storage",
            branch: "main",
            traits: [.trait(name: "Generational", condition: .when(traits: ["Concurrency"])), .trait(name: "Memory", condition: .when(traits: ["Concurrency"]))]
        ),
        .package(url: "https://github.com/rule-codes/memory", branch: "main"),
        .package(url: "https://github.com/rule-codes/lock", branch: "main"),
        .package(url: "https://github.com/rule-codes/buffer", branch: "main", traits: ["Linear", "Ring", "Sharing"]),
        .package(
            url: "https://github.com/rule-codes/space",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/ownership",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/effect",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/index",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/iterator",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/either",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/collection", branch: "main", traits: ["TaggedCollection"]),
        .package(url: "https://github.com/rule-codes/store", branch: "main"),
    ],
    targets: [

        .target(
            name: "Pool",
            dependencies: [
                .product(name: "Async", package: "async"),
                .product(name: "Async Lifecycle", package: "async"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Effect", package: "effect"),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Space", package: "space"),
            ]
        ),

        .target(
            name: "Pool Bounded",
            dependencies: [
                .product(name: "Lock", package: "lock", condition: .when(traits: ["Concurrency"])),
                .target(name: "Pool"),
                .product(name: "Buffer Linear", package: "buffer", condition: .when(traits: ["Concurrency"])),
                .product(name: "Buffer Sharing", package: "buffer", condition: .when(traits: ["Concurrency"])),
                .product(name: "Memory", package: "memory", condition: .when(traits: ["Concurrency"])),
                .product(name: "Buffer", package: "buffer", condition: .when(traits: ["Concurrency"])),
                .product(name: "Stack", package: "stack", condition: .when(traits: ["Concurrency"])),
                .product(name: "Array", package: "array", condition: .when(traits: ["Concurrency"])),
                .product(name: "Fixed", package: "fixed", condition: .when(traits: ["Concurrency"])),
                .product(name: "Index", package: "index", condition: .when(traits: ["Concurrency"])),
                .product(name: "Ordinal", package: "ordinal", condition: .when(traits: ["Concurrency"])),
                .product(name: "Iterator", package: "iterator", condition: .when(traits: ["Concurrency"])),
                .product(name: "Async", package: "async", condition: .when(traits: ["Concurrency"])),
                .product(name: "Async Waiter", package: "async", condition: .when(traits: ["Concurrency"])),
                .product(name: "Async Lifecycle", package: "async", condition: .when(traits: ["Concurrency"])),
                .product(name: "Queue", package: "queue", condition: .when(traits: ["Concurrency"])),
                .product(name: "Async Promise", package: "async", condition: .when(traits: ["Concurrency"])),
                .product(name: "Space", package: "space", condition: .when(traits: ["Concurrency"])),
                .product(name: "Ownership", package: "ownership", condition: .when(traits: ["Concurrency"])),
                .product(name: "Either", package: "either", condition: .when(traits: ["Concurrency"])),
                .product(name: "Collection", package: "collection", condition: .when(traits: ["Concurrency"])),
                .product(name: "Buffer Ring", package: "buffer", condition: .when(traits: ["Concurrency"])),
                .product(name: "Storage", package: "storage", condition: .when(traits: ["Concurrency"])),
                .product(name: "Store", package: "store", condition: .when(traits: ["Concurrency"])),
            ]
        ),

        .target(
            name: "Pool Unbounded",
            dependencies: [
                .target(name: "Pool"),
                .product(name: "Lock", package: "lock", condition: .when(traits: ["Unbounded"])),
            ]
        ),

        .testTarget(
            name: "Pool Tests",
            dependencies: [
                .target(name: "Pool"),
                .target(name: "Pool Bounded"),
                .target(name: "Pool Unbounded"),
                .product(name: "Async", package: "async"),
                .product(name: "Async Promise", package: "async"),
                .product(name: "Async Waiter", package: "async"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Fixed", package: "fixed", condition: .when(traits: ["Concurrency"])),
                .product(name: "Either", package: "either", condition: .when(traits: ["Concurrency"])),
                .product(name: "Ownership", package: "ownership"),
            ],
            path: "Tests/Pool Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
