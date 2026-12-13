// swift-tools-version:5.9
// Pacote só para testar o núcleo (Sources/Core) fora do Xcode: `swift test`.
// O app e os widgets são compilados pelo DriveLab.xcodeproj.
import PackageDescription

let package = Package(
    name: "DriveCore",
    platforms: [.macOS(.v13), .iOS(.v17)],
    products: [.library(name: "DriveCore", targets: ["DriveCore"])],
    targets: [
        .target(name: "DriveCore", path: "Sources/Core"),
        .testTarget(name: "DriveCoreTests", dependencies: ["DriveCore"], path: "Tests/DriveCoreTests"),
    ]
)
