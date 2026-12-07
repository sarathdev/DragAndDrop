// Intentionally empty.
//
// DragAndDrop is written in Swift. Having one Swift file in an otherwise
// Objective-C app target makes Xcode link the Swift runtime libraries the
// package needs. Without it, the link step can fail with undefined
// `_swift_…` symbols.
