// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "SwiftDataChat",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(
            name: "SwiftDataChat",
            targets: ["SwiftDataChat"]
        )
    ],
    dependencies: [],
    targets: [
        .systemLibrary(
            name: "CSQLite",
            providers: [
                .apt(["libsqlite3-dev"]),
                .brew(["sqlite3"])
            ]
        ),
        .target(
            name: "SwiftDataChat",
            dependencies: ["CSQLite"]
        ),
        .testTarget(
            name: "SwiftDataChatTests",
            dependencies: ["SwiftDataChat"]
        )
    ]
)
