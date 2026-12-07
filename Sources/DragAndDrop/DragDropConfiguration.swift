#if canImport(UIKit)
import UIKit

/// How a dragged view is judged to be over a drop zone.
@objc(DNDDropHitTestMode)
public enum DropHitTestMode: Int {
    /// The view's centre must be inside the zone.
    case center = 0
    /// At least ``DragDropConfiguration/minimumOverlapFraction`` of the
    /// view's area must be inside the zone.
    case overlap = 1
}

/// Settings for a ``DragDropController``.
///
/// The controller reads these every time a drag moves, so changes take
/// effect immediately.
@objc(DNDDragDropConfiguration)
public final class DragDropConfiguration: NSObject {
    /// Defaults to ``DropHitTestMode/center``.
    @objc public var hitTestMode: DropHitTestMode = .center

    /// The fraction of a view's area, from 0 to 1, that must cover a zone
    /// when ``hitTestMode`` is ``DropHitTestMode/overlap``. Defaults to 0.5.
    @objc public var minimumOverlapFraction: CGFloat = 0.5

    /// Whether a dragged view must stay wholly inside the container.
    /// Defaults to `true`.
    @objc public var keepsItemsInsideContainer: Bool = true

    /// Extra margin inside the container that dragged views may not enter.
    /// Used when ``keepsItemsInsideContainer`` is on. Defaults to zero.
    @objc public var containerInsets: UIEdgeInsets = .zero

    /// Whether a view released outside every zone returns to where it
    /// started. Defaults to `true`.
    @objc public var snapsBackOnMiss: Bool = true

    /// How much a view grows while it is being dragged. 1 disables the
    /// effect. Defaults to 1.1.
    @objc public var liftScale: CGFloat = 1.1

    /// The length of the lift, settle and snap-back animations, in seconds.
    /// 0 applies changes immediately. Defaults to 0.25.
    @objc public var animationDuration: TimeInterval = 0.25

    @objc public override init() {
        super.init()
    }
}
#endif
