#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Distances to keep between a dragged item and each edge of its container.
public struct DragInsets: Equatable, Sendable {
    public var top: CGFloat
    public var left: CGFloat
    public var bottom: CGFloat
    public var right: CGFloat

    public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    public static let zero = DragInsets()
}

/// How an item is judged to be over a drop zone.
public enum DropHitTest: Equatable, Sendable {
    /// The item's centre must be inside the zone.
    case center
    /// At least this fraction of the item's area, from 0 to 1, must be
    /// inside the zone.
    case overlap(minimumFraction: CGFloat)
}

/// Rules that govern a drag.
public struct DragConfiguration: Equatable, Sendable {
    public var hitTest: DropHitTest
    /// Whether the whole item must stay inside the container while dragged.
    public var keepsItemInsideBounds: Bool
    /// Extra margin inside the container, used when `keepsItemInsideBounds` is on.
    public var boundsInsets: DragInsets
    /// Whether an item released outside every zone returns to where it started.
    public var snapsBackOnMiss: Bool

    public init(
        hitTest: DropHitTest = .center,
        keepsItemInsideBounds: Bool = true,
        boundsInsets: DragInsets = .zero,
        snapsBackOnMiss: Bool = true
    ) {
        self.hitTest = hitTest
        self.keepsItemInsideBounds = keepsItemInsideBounds
        self.boundsInsets = boundsInsets
        self.snapsBackOnMiss = snapsBackOnMiss
    }
}
