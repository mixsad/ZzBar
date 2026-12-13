// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ZzBar",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ZzBar", targets: ["ZzBar"]),
        .library(name: "ZzBarCore", targets: ["ZzBarCore"])
    ],
    targets: [
        // 与 UI 无关的状态采集、格式化与图标语义，可被单元测试直接覆盖。
        .target(
            name: "ZzBarCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // AppKit / SwiftUI 外壳。
        .executableTarget(
            name: "ZzBar",
            dependencies: ["ZzBarCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "ZzBarCoreTests",
            dependencies: ["ZzBarCore"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
