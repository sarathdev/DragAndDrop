#if canImport(UIKit)
import UIKit

/// Receives the events of a ``DragDropController``. Every method is optional.
@MainActor
@objc(DNDDragDropDelegate)
public protocol DragDropDelegate: AnyObject {
    /// Asks whether a view may be dragged right now. Return `false` to
    /// refuse. When not implemented, dragging is allowed.
    @objc(dragDropController:shouldBeginDraggingView:)
    optional func dragDropController(_ controller: DragDropController, shouldBeginDragging view: UIView) -> Bool

    /// A view was picked up.
    @objc(dragDropController:didBeginDraggingView:)
    optional func dragDropController(_ controller: DragDropController, didBeginDragging view: UIView)

    /// A dragged view moved onto a drop zone. Use this to highlight the zone.
    @objc(dragDropController:view:didEnterZone:)
    optional func dragDropController(_ controller: DragDropController, view: UIView, didEnterZone identifier: String)

    /// A dragged view moved off a drop zone.
    @objc(dragDropController:view:didExitZone:)
    optional func dragDropController(_ controller: DragDropController, view: UIView, didExitZone identifier: String)

    /// A view was released over a drop zone. The view is left where it was
    /// released; remove or reposition it here as your app requires.
    @objc(dragDropController:didDropView:inZone:)
    optional func dragDropController(_ controller: DragDropController, didDrop view: UIView, inZone identifier: String)

    /// A drag ended without a drop: the view was released outside every
    /// zone, or the gesture was interrupted.
    @objc(dragDropController:didCancelDraggingView:)
    optional func dragDropController(_ controller: DragDropController, didCancelDragging view: UIView)
}
#endif
