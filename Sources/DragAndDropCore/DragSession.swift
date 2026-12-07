#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// What changed after a drag moved.
public struct DragUpdate: Equatable, Sendable {
    /// Where the item's centre should now be.
    public let center: CGPoint
    /// The zone the item is over, if any.
    public let zoneID: String?
    /// The zone the item moved onto during this update, if any.
    public let enteredZoneID: String?
    /// The zone the item moved off during this update, if any.
    public let exitedZoneID: String?
}

/// How a drag ended.
public enum DropOutcome: Equatable, Sendable {
    /// The item was released over a zone.
    case dropped(zoneID: String, center: CGPoint)
    /// The item was released outside every zone. `restingCenter` is where it
    /// should end up: its starting point when `snappedBack` is true,
    /// otherwise where it was released.
    case missed(restingCenter: CGPoint, snappedBack: Bool)
}

/// Tracks one item from the moment it is picked up until it is released.
///
/// A session holds no reference to views. Feed it touch locations and it
/// answers with where the item belongs and which zone it is over. Create a
/// new session for every drag, so nothing carries over from the last one.
///
/// All points and frames are in the container's coordinate space.
public struct DragSession: Equatable, Sendable {
    /// The item's size, fixed for the length of the drag.
    public let itemSize: CGSize
    /// Where the item's centre was when the drag began.
    public let originCenter: CGPoint
    /// Where the item's centre is now.
    public private(set) var center: CGPoint
    /// The zone the item is currently over, if any.
    public private(set) var currentZoneID: String?

    /// The distance from the item's centre to the point where it was grabbed.
    private let grabOffset: CGPoint

    /// Begins a drag.
    ///
    /// - Parameters:
    ///   - itemFrame: The item's frame before it moves.
    ///   - touchLocation: Where the item was grabbed. Remembering this keeps
    ///     the item from jumping so that its centre sits under the finger.
    public init(itemFrame: CGRect, touchLocation: CGPoint) {
        let center = CGPoint(x: itemFrame.midX, y: itemFrame.midY)
        self.itemSize = itemFrame.size
        self.originCenter = center
        self.center = center
        self.currentZoneID = nil
        self.grabOffset = CGPoint(x: touchLocation.x - center.x, y: touchLocation.y - center.y)
    }

    /// The item's current frame.
    public var itemFrame: CGRect {
        DragGeometry.frame(center: center, size: itemSize)
    }

    /// Moves the item to follow a touch.
    ///
    /// The container bounds and zones are passed on every call, so a layout
    /// change in the middle of a drag, such as a rotation, is respected.
    public mutating func move(
        to touchLocation: CGPoint,
        in bounds: CGRect,
        zones: [DropZone],
        configuration: DragConfiguration = DragConfiguration()
    ) -> DragUpdate {
        var newCenter = CGPoint(x: touchLocation.x - grabOffset.x, y: touchLocation.y - grabOffset.y)
        if configuration.keepsItemInsideBounds {
            newCenter = DragGeometry.clampedCenter(
                newCenter,
                itemSize: itemSize,
                bounds: bounds,
                insets: configuration.boundsInsets
            )
        }
        center = newCenter

        let previousZoneID = currentZoneID
        let zoneID = DragGeometry.zone(under: itemFrame, among: zones, hitTest: configuration.hitTest)?.id
        currentZoneID = zoneID

        let changed = zoneID != previousZoneID
        return DragUpdate(
            center: newCenter,
            zoneID: zoneID,
            enteredZoneID: changed ? zoneID : nil,
            exitedZoneID: changed ? previousZoneID : nil
        )
    }

    /// Ends the drag where the item currently is.
    public func finish(
        zones: [DropZone],
        configuration: DragConfiguration = DragConfiguration()
    ) -> DropOutcome {
        if let zone = DragGeometry.zone(under: itemFrame, among: zones, hitTest: configuration.hitTest) {
            return .dropped(zoneID: zone.id, center: center)
        }
        if configuration.snapsBackOnMiss {
            return .missed(restingCenter: originCenter, snappedBack: true)
        }
        return .missed(restingCenter: center, snappedBack: false)
    }

    /// Abandons the drag, for example when the gesture is interrupted. The
    /// item always returns to where it started.
    public func cancel() -> DropOutcome {
        .missed(restingCenter: originCenter, snappedBack: true)
    }
}
