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
    ],
    traits: [
        .trait(
            name: "Concurrency",
            description: "Enable asynchronous bounded resource pooling."
        )
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/async",
            branch: "main"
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
            url: "https://github.com/rule-codes/buffer-linear",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/ownership-shared",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/storage",
            branch: "main",
            traits: [.trait(name: "Generational", condition: .when(traits: ["Concurrency"])), .trait(name: "Memory", condition: .when(traits: ["Concurrency"]))]
        ),
        .package(
            url: "https://github.com/rule-codes/memory",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/memory-allocation",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/buffer",
            branch: "main"
        ),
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
        .package(url: "https://github.com/rule-codes/buffer-ring", branch: "main"),
        .package(url: "https://github.com/rule-codes/store", branch: "main"),
    ],
    targets: [

        .target(
            name: "Pool",
            dependencies: [
                .product(name: "Async", package: "async"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Effect", package: "effect"),
                .product(name: "Ownership", package: "ownership"),
                .product(name: "Space", package: "space"),
            ]
        ),

        .target(
            name: "Pool Bounded",
            dependencies: [
                .target(name: "Pool"),
                .product(name: "Buffer Linear Bounded Primitive", package: "buffer-linear"),
                .product(name: "Buffer Linear Primitive", package: "buffer-linear"),
                .product(name: "Ownership Shared Primitive", package: "ownership-shared"),
                .product(name: "Memory", package: "memory"),
                .product(
                    name: "Memory Allocator",
                    package: "memory-allocation"
                ),
                .product(name: "Buffer", package: "buffer"),
                .product(
                    name: "Stack",
                    package: "stack"
                ),
                .product(
                    name: "Array Primitive",
                    package: "array"
                ),
                .product(
                    name: "Array",
                    package: "array"
                ),
                .product(
                    name: "Fixed",
                    package: "fixed"
                ),
                .product(
                    name: "Index",
                    package: "index"
                ),
                .product(name: "Ordinal", package: "ordinal"),
                .product(
                    name: "Iterator",
                    package: "iterator"
                ),
                .product(
                    name: "Async",
                    package: "async"
                ),
                .product(
                    name: "Async Waiter",
                    package: "async"
                ),
                .product(
                    name: "Async Mutex",
                    package: "async"
                ),
                .product(
                    name: "Queue Primitive",
                    package: "queue"
                ),
                .product(
                    name: "Queue",
                    package: "queue"
                ),
                .product(
                    name: "Async Promise",
                    package: "async"
                ),
                .product(
                    name: "Space",
                    package: "space"
                ),
                .product(
                    name: "Ownership",
                    package: "ownership"
                ),
                .product(
                    name: "Either",
                    package: "either"
                ),
                .product(name: "Collection", package: "collection"),
                .product(name: "Buffer Ring Primitive", package: "buffer-ring"),
                .product(name: "Memory Allocator Pool", package: "memory-allocation"),
                .product(name: "Memory Pool", package: "memory-allocation"),
                .product(name: "Storage", package: "storage"),
                .product(name: "Store", package: "store"),
            ]
        ),

        .testTarget(
            name: "Pool Tests",
            dependencies: [
                .target(name: "Pool"),
                .target(name: "Pool Bounded"),
                .product(name: "Async", package: "async"),
                .product(name: "Array", package: "array"),
                .product(name: "Fixed", package: "fixed"),
                .product(name: "Collection", package: "collection"),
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
