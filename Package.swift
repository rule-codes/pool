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
            name: "Pool Primitive",
            targets: ["Pool Primitive"]
        ),

        .library(
            name: "Pool Scope",
            targets: ["Pool Scope"]
        ),
        .library(
            name: "Pool ID",
            targets: ["Pool ID"]
        ),
        .library(
            name: "Pool Error",
            targets: ["Pool Error"]
        ),
        .library(
            name: "Pool Capacity",
            targets: ["Pool Capacity"]
        ),

        .library(
            name: "Pool Lifecycle",
            targets: ["Pool Lifecycle"]
        ),
        .library(
            name: "Pool Metrics",
            targets: ["Pool Metrics"]
        ),

        .library(
            name: "Pool Acquire",
            targets: ["Pool Acquire"]
        ),
        .library(
            name: "Pool Release",
            targets: ["Pool Release"]
        ),

        .library(
            name: "Pool Bounded",
            targets: ["Pool Bounded"]
        ),

        .library(
            name: "Pool",
            targets: ["Pool"]
        ),
        .library(
            name: "Pool Test Support",
            targets: ["Pool Test Support"]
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
        .package(url: "https://github.com/rule-codes/async-waiter", branch: "main"),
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
            name: "Pool Primitive",
            dependencies: []
        ),

        .target(
            name: "Pool Scope",
            dependencies: [
                .target(name: "Pool Primitive"),
                .product(name: "Space", package: "space"),
                .product(name: "Async", package: "async"),
            ]
        ),
        .target(
            name: "Pool ID",
            dependencies: [
                .target(name: "Pool Primitive"),
                .target(name: "Pool Scope"),
                .product(name: "Space", package: "space"),
            ]
        ),
        .target(
            name: "Pool Error",
            dependencies: [
                .target(name: "Pool Primitive"),
                .target(name: "Pool Scope"),
                .target(name: "Pool ID"),
            ]
        ),
        .target(
            name: "Pool Capacity",
            dependencies: [
                .target(name: "Pool Primitive"),
                .target(name: "Pool Error"),
            ]
        ),

        .target(
            name: "Pool Lifecycle",
            dependencies: [
                .target(name: "Pool Primitive"),
                .product(name: "Async", package: "async"),
            ]
        ),
        .target(
            name: "Pool Metrics",
            dependencies: [
                .target(name: "Pool Primitive")
            ]
        ),

        .target(
            name: "Pool Acquire",
            dependencies: [
                .target(name: "Pool Primitive"),
                .target(name: "Pool Scope"),
                .target(name: "Pool Error"),
                .product(name: "Effect", package: "effect"),
                .product(name: "Ownership", package: "ownership"),
            ]
        ),
        .target(
            name: "Pool Release",
            dependencies: [
                .target(name: "Pool Primitive"),
                .target(name: "Pool Scope"),
                .target(name: "Pool ID"),
                .product(name: "Effect", package: "effect"),
                .product(name: "Ownership", package: "ownership"),
            ]
        ),

        .target(
            name: "Pool Bounded",
            dependencies: [
                .target(name: "Pool Primitive", condition: .when(traits: ["Concurrency"])),
                .target(name: "Pool Scope", condition: .when(traits: ["Concurrency"])),
                .target(name: "Pool ID", condition: .when(traits: ["Concurrency"])),
                .target(name: "Pool Error", condition: .when(traits: ["Concurrency"])),
                .target(
                    name: "Pool Capacity",
                    condition: .when(traits: ["Concurrency"])
                ),
                .target(
                    name: "Pool Lifecycle",
                    condition: .when(traits: ["Concurrency"])
                ),
                .target(name: "Pool Metrics", condition: .when(traits: ["Concurrency"])),
                .product(name: "Buffer Linear Bounded Primitive", package: "buffer-linear", condition: .when(traits: ["Concurrency"])),
                .product(name: "Buffer Linear Primitive", package: "buffer-linear", condition: .when(traits: ["Concurrency"])),
                .product(name: "Ownership Shared Primitive", package: "ownership-shared", condition: .when(traits: ["Concurrency"])),
                .product(name: "Memory", package: "memory", condition: .when(traits: ["Concurrency"])),
                .product(
                    name: "Memory Allocator",
                    package: "memory-allocation",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(name: "Buffer", package: "buffer", condition: .when(traits: ["Concurrency"])),
                .product(
                    name: "Stack",
                    package: "stack",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Array Primitive",
                    package: "array",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Array",
                    package: "array",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Fixed",
                    package: "fixed",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Index",
                    package: "index",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(name: "Ordinal", package: "ordinal", condition: .when(traits: ["Concurrency"])),
                .product(
                    name: "Iterator",
                    package: "iterator",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Async",
                    package: "async",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Async Waiter",
                    package: "async-waiter",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Async Mutex",
                    package: "async",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Queue Primitive",
                    package: "queue",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Queue",
                    package: "queue",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Async Promise",
                    package: "async",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Space",
                    package: "space",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Ownership",
                    package: "ownership",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(
                    name: "Either",
                    package: "either",
                    condition: .when(traits: ["Concurrency"])
                ),
                .product(name: "Collection", package: "collection"),
                .product(name: "Buffer Ring Primitive", package: "buffer-ring", condition: .when(traits: ["Concurrency"])),
                .product(name: "Memory Allocator Pool", package: "memory-allocation", condition: .when(traits: ["Concurrency"])),
                .product(name: "Memory Pool", package: "memory-allocation", condition: .when(traits: ["Concurrency"])),
                .product(name: "Storage", package: "storage", condition: .when(traits: ["Concurrency"])),
                .product(name: "Store", package: "store", condition: .when(traits: ["Concurrency"])),
            ]
        ),

        .target(
            name: "Pool",
            dependencies: [
                .target(name: "Pool Primitive"),
                .target(name: "Pool Scope"),
                .target(name: "Pool ID"),
                .target(name: "Pool Error"),
                .target(name: "Pool Capacity"),
                .target(name: "Pool Lifecycle"),
                .target(name: "Pool Metrics"),
                .target(name: "Pool Acquire"),
                .target(name: "Pool Release"),
                .target(name: "Pool Bounded", condition: .when(traits: ["Concurrency"])),
            ]
        ),

        .target(
            name: "Pool Test Support",
            dependencies: [
                .target(name: "Pool"),
                .product(name: "Index Test Support", package: "index"),
            ],
            path: "Tests/Support"
        ),

        .testTarget(
            name: "Pool Tests",
            dependencies: [
                .target(name: "Pool"),
                .target(name: "Pool Test Support"),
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
