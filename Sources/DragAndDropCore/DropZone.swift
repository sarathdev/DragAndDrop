#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// An area that accepts dropped items.
public struct DropZone: Equatable, Sendable {
    /// Identifies the zone in drag updates and drop outcomes.
    public let id: String
    /// The zone's frame, in the container's coordinate space.
    public var frame: CGRect
    /// A disabled zone is ignored by hit-testing.
    public var isEnabled: Bool

    public init(id: String, frame: CGRect, isEnabled: Bool = true) {
        self.id = id
        self.frame = frame
        self.isEnabled = isEnabled
    }
}
