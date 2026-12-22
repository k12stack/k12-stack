// swift-tools-version:6.0
// K12StackCore: the part of the iPhone app that needs no screen and no Apple account.
// It understands what a person said, decides which server function answers it, and builds the requests.
// Foundation and Compression only, so `swift test` runs it on any Mac build machine.
import PackageDescription

let package = Package(
    name: "K12StackCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
        .watchOS(.v11),
    ],
    products: [
        .library(name: "K12StackCore", targets: ["K12StackCore"]),
    ],
    targets: [
        .target(
            name: "K12StackCore",
            path: "Sources/K12StackCore"
        ),
        .testTarget(
            name: "K12StackCoreTests",
            dependencies: ["K12StackCore"],
            path: "Tests/K12StackCoreTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
