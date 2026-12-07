#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// Pure geometry used by ``DragSession``.
enum DragGeometry {
    static func frame(center: CGPoint, size: CGSize) -> CGRect {
        CGRect(
            x: center.x - size.width / 2,
            y: center.y - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    /// Moves `center` the least distance needed for an item of `itemSize`
    /// to fit inside `bounds` reduced by `insets`. On an axis where the
    /// item is larger than the available space, it is centred instead.
    static func clampedCenter(
        _ center: CGPoint,
        itemSize: CGSize,
        bounds: CGRect,
        insets: DragInsets
    ) -> CGPoint {
        CGPoint(
            x: clamp(
                center.x,
                itemLength: itemSize.width,
                lower: bounds.minX + insets.left,
                upper: bounds.maxX - insets.right
            ),
            y: clamp(
                center.y,
                itemLength: itemSize.height,
                lower: bounds.minY + insets.top,
                upper: bounds.maxY - insets.bottom
            )
        )
    }

    private static func clamp(
        _ value: CGFloat,
        itemLength: CGFloat,
        lower: CGFloat,
        upper: CGFloat
    ) -> CGFloat {
        let minimum = lower + itemLength / 2
        let maximum = upper - itemLength / 2
        guard minimum <= maximum else { return (lower + upper) / 2 }
        return min(max(value, minimum), maximum)
    }

    /// The fraction of `itemFrame`'s area that lies inside `zoneFrame`, from 0 to 1.
    static func overlapFraction(of itemFrame: CGRect, in zoneFrame: CGRect) -> CGFloat {
        let itemArea = itemFrame.width * itemFrame.height
        guard itemArea > 0 else { return 0 }
        let intersection = itemFrame.intersection(zoneFrame)
        guard !intersection.isNull else { return 0 }
        return (intersection.width * intersection.height) / itemArea
    }

    /// The enabled zone the item is over, if any.
    ///
    /// When several zones qualify, the one covering most of the item wins.
    /// Zones that tie are resolved in favour of the one listed first.
    static func zone(
        under itemFrame: CGRect,
        among zones: [DropZone],
        hitTest: DropHitTest
    ) -> DropZone? {
        let center = CGPoint(x: itemFrame.midX, y: itemFrame.midY)
        var best: (zone: DropZone, overlap: CGFloat)?

        for zone in zones where zone.isEnabled {
            let overlap = overlapFraction(of: itemFrame, in: zone.frame)
            let qualifies: Bool
            switch hitTest {
            case .center:
                qualifies = zone.frame.contains(center)
            case .overlap(let minimumFraction):
                qualifies = overlap > 0 && overlap >= minimumFraction
            }
            guard qualifies else { continue }
            if let current = best, current.overlap >= overlap { continue }
            best = (zone, overlap)
        }
        return best?.zone
    }
}
