// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DragAndDrop",
    platforms: [
        .iOS(.v15),
    ],
    products: [
        .library(name: "DragAndDrop", targets: ["DragAndDrop"]),
    ],
    targets: [
        // Pure geometry and rules. No UIKit, so its tests run on macOS.
        .target(name: "DragAndDropCore"),
        // The UIKit API, usable from Swift and Objective-C.
        .target(name: "DragAndDrop", dependencies: ["DragAndDropCore"]),
        .testTarget(name: "DragAndDropCoreTests", dependencies: ["DragAndDropCore"]),
        .testTarget(name: "DragAndDropTests", dependencies: ["DragAndDrop"]),
        // Written in Objective-C to prove the API is usable from it.
        .testTarget(name: "DragAndDropObjCTests", dependencies: ["DragAndDrop"]),
    ]
)
