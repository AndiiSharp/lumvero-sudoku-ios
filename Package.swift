// swift-tools-version:5.9
import PackageDescription

// Ermöglicht Engine-Tests ohne Xcode (z. B. auf Linux): `swift test`
// Die iOS-App selbst wird über SudokuMaster.xcodeproj gebaut.
let package = Package(
    name: "SudokuMaster",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "SudokuEngine", path: "SudokuMaster/Engine"),
        .testTarget(name: "SudokuEngineTests", dependencies: ["SudokuEngine"], path: "SudokuMasterTests"),
    ]
)
