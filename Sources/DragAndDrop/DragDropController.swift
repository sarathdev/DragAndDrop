#if canImport(UIKit)
import DragAndDropCore
import UIKit

/// Lets the user drag views around a container and drop them on zones.
///
/// ```swift
/// let controller = DragDropController(containerView: view)
/// controller.delegate = self
/// controller.addDraggable(itemView)
/// controller.addDropZone(cartView, identifier: "cart")
/// ```
///
/// The controller attaches a pan gesture recognizer to each draggable view.
/// It keeps only weak references to views, so keep a strong reference to the
/// controller for as long as dragging should work, and call ``removeAll()``
/// before discarding it while its views are still on screen.
@MainActor
@objc(DNDDragDropController)
public final class DragDropController: NSObject {
    /// The view that dragged views are confined to. Drop zones and draggable
    /// views must be in the same view hierarchy as the container.
    @objc public private(set) weak var containerView: UIView?

    @objc public weak var delegate: DragDropDelegate?

    @objc public var configuration: DragDropConfiguration

    private final class Draggable {
        weak var view: UIView?
        let recognizer: UIPanGestureRecognizer

        init(view: UIView, recognizer: UIPanGestureRecognizer) {
            self.view = view
            self.recognizer = recognizer
        }
    }

    private final class Zone {
        let identifier: String
        weak var view: UIView?
        var isEnabled = true

        init(identifier: String, view: UIView) {
            self.identifier = identifier
            self.view = view
        }
    }

    private struct ActiveDrag {
        var session: DragSession
        let originalTransform: CGAffineTransform
    }

    private var draggables: [Draggable] = []
    private var zones: [Zone] = []
    private var activeDrags: [ObjectIdentifier: ActiveDrag] = [:]

    @objc public init(containerView: UIView, configuration: DragDropConfiguration) {
        self.containerView = containerView
        self.configuration = configuration
        super.init()
    }

    @objc public convenience init(containerView: UIView) {
        self.init(containerView: containerView, configuration: DragDropConfiguration())
    }

    // MARK: - Draggable views

    /// Makes a view draggable. Turns on user interaction for the view, which
    /// image views have off by default. Adding the same view twice has no effect.
    @objc(addDraggableView:)
    public func addDraggable(_ view: UIView) {
        pruneReleasedViews()
        guard !isDraggable(view) else { return }

        let recognizer = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        recognizer.maximumNumberOfTouches = 1
        view.addGestureRecognizer(recognizer)
        view.isUserInteractionEnabled = true
        draggables.append(Draggable(view: view, recognizer: recognizer))
    }

    /// Stops a view from being draggable. A drag in progress is cancelled.
    @objc(removeDraggableView:)
    public func removeDraggable(_ view: UIView) {
        cancelDrag(of: view)
        draggables.removeAll { draggable in
            guard draggable.view === view else { return false }
            view.removeGestureRecognizer(draggable.recognizer)
            return true
        }
    }

    /// The views that are currently draggable, in the order they were added.
    @objc public var draggableViews: [UIView] {
        draggables.compactMap { $0.view }
    }

    @objc(isDraggableView:)
    public func isDraggable(_ view: UIView) -> Bool {
        draggables.contains { $0.view === view }
    }

    // MARK: - Drop zones

    /// Makes a view a drop zone. The zone tracks the view's frame, so it
    /// stays correct through layout changes. A hidden view is not a target.
    /// Adding a zone with an identifier already in use replaces that zone.
    @objc(addDropZoneView:identifier:)
    public func addDropZone(_ view: UIView, identifier: String) {
        pruneReleasedViews()
        zones.removeAll { $0.identifier == identifier }
        zones.append(Zone(identifier: identifier, view: view))
    }

    @objc(removeDropZoneWithIdentifier:)
    public func removeDropZone(withIdentifier identifier: String) {
        zones.removeAll { $0.identifier == identifier }
    }

    /// Turns a zone on or off without removing it. Views cannot be dropped
    /// on a disabled zone.
    @objc(setDropZoneEnabled:forIdentifier:)
    public func setDropZoneEnabled(_ isEnabled: Bool, forIdentifier identifier: String) {
        zones.first { $0.identifier == identifier }?.isEnabled = isEnabled
    }

    /// Whether a zone exists and is enabled.
    @objc(isDropZoneEnabledForIdentifier:)
    public func isDropZoneEnabled(forIdentifier identifier: String) -> Bool {
        zones.first { $0.identifier == identifier }?.isEnabled ?? false
    }

    /// The identifiers of the current zones, in the order they were added.
    @objc public var dropZoneIdentifiers: [String] {
        zones.filter { $0.view != nil }.map { $0.identifier }
    }

    // MARK: - State

    /// Whether any view is being dragged right now.
    @objc public var isDragging: Bool {
        !activeDrags.isEmpty
    }

    /// Cancels any drags and removes every draggable view and drop zone.
    @objc public func removeAll() {
        for view in draggableViews {
            removeDraggable(view)
        }
        draggables.removeAll()
        zones.removeAll()
        activeDrags.removeAll()
    }

    // MARK: - Dropping without a gesture

    /// Drops a view on a zone as if the user had dragged it there.
    ///
    /// Use this to offer the same action without a drag, for example from an
    /// accessibility custom action or a button. The view moves to the centre
    /// of the zone and the delegate receives the drop.
    ///
    /// - Returns: `false`, with nothing changed, when the view is not
    ///   draggable or is mid-drag, when the zone is missing, disabled or
    ///   hidden, or when the delegate refuses the drag.
    @objc(dropView:inZoneWithIdentifier:)
    @discardableResult
    public func drop(_ view: UIView, inZoneWithIdentifier identifier: String) -> Bool {
        guard isDraggable(view),
              activeDrags[ObjectIdentifier(view)] == nil,
              let superview = view.superview,
              let zone = zones.first(where: { $0.identifier == identifier }),
              zone.isEnabled,
              let zoneView = zone.view,
              !zoneView.isHidden
        else { return false }

        if delegate?.dragDropController?(self, shouldBeginDragging: view) == false {
            return false
        }

        let zoneCenter = CGPoint(x: zoneView.bounds.midX, y: zoneView.bounds.midY)
        let target = zoneView.convert(zoneCenter, to: superview)
        superview.bringSubviewToFront(view)
        animate { view.center = target }
        delegate?.dragDropController?(self, didDrop: view, inZone: identifier)
        return true
    }

    // MARK: - Drag lifecycle

    // These four methods are the whole drag. The pan handler below only
    // forwards gesture states to them, which lets tests drive a drag without
    // synthesizing touches.

    @discardableResult
    func beginDrag(of view: UIView, at location: CGPoint) -> Bool {
        let key = ObjectIdentifier(view)
        guard let container = containerView,
              let superview = view.superview,
              isDraggable(view),
              activeDrags[key] == nil
        else { return false }

        if delegate?.dragDropController?(self, shouldBeginDragging: view) == false {
            return false
        }

        // Built from centre and bounds rather than `frame`, which is
        // undefined once a view has a transform.
        let center = container.convert(view.center, from: superview)
        let size = view.bounds.size
        let frame = CGRect(
            x: center.x - size.width / 2,
            y: center.y - size.height / 2,
            width: size.width,
            height: size.height
        )
        let originalTransform = view.transform
        activeDrags[key] = ActiveDrag(
            session: DragSession(itemFrame: frame, touchLocation: location),
            originalTransform: originalTransform
        )

        superview.bringSubviewToFront(view)
        let scale = configuration.liftScale
        animate { view.transform = originalTransform.scaledBy(x: scale, y: scale) }
        delegate?.dragDropController?(self, didBeginDragging: view)
        return true
    }

    func moveDrag(of view: UIView, to location: CGPoint) {
        let key = ObjectIdentifier(view)
        guard let container = containerView,
              let superview = view.superview,
              var drag = activeDrags[key]
        else { return }

        let update = drag.session.move(
            to: location,
            in: container.bounds,
            zones: currentZones(in: container),
            configuration: coreConfiguration
        )
        activeDrags[key] = drag
        view.center = container.convert(update.center, to: superview)

        if let exited = update.exitedZoneID {
            delegate?.dragDropController?(self, view: view, didExitZone: exited)
        }
        if let entered = update.enteredZoneID {
            delegate?.dragDropController?(self, view: view, didEnterZone: entered)
        }
    }

    func endDrag(of view: UIView) {
        guard let drag = activeDrags.removeValue(forKey: ObjectIdentifier(view)) else { return }
        let zones = containerView.map { currentZones(in: $0) } ?? []
        settle(view, after: drag, outcome: drag.session.finish(zones: zones, configuration: coreConfiguration))
    }

    func cancelDrag(of view: UIView) {
        guard let drag = activeDrags.removeValue(forKey: ObjectIdentifier(view)) else { return }
        settle(view, after: drag, outcome: drag.session.cancel())
    }

    private func settle(_ view: UIView, after drag: ActiveDrag, outcome: DropOutcome) {
        let originalTransform = drag.originalTransform
        switch outcome {
        case .dropped(let zoneID, _):
            animate { view.transform = originalTransform }
            delegate?.dragDropController?(self, didDrop: view, inZone: zoneID)
        case .missed(let restingCenter, _):
            var target = view.center
            if let container = containerView, let superview = view.superview {
                target = container.convert(restingCenter, to: superview)
            }
            animate {
                view.center = target
                view.transform = originalTransform
            }
            delegate?.dragDropController?(self, didCancelDragging: view)
        }
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        guard let view = recognizer.view, let container = containerView else { return }
        let location = recognizer.location(in: container)

        switch recognizer.state {
        case .began:
            if !beginDrag(of: view, at: location) {
                // Ends this gesture so it stops delivering updates.
                recognizer.isEnabled = false
                recognizer.isEnabled = true
            }
        case .changed:
            moveDrag(of: view, to: location)
        case .ended:
            moveDrag(of: view, to: location)
            endDrag(of: view)
        case .cancelled, .failed:
            cancelDrag(of: view)
        default:
            break
        }
    }

    // MARK: - Helpers

    private var coreConfiguration: DragConfiguration {
        let hitTest: DropHitTest
        switch configuration.hitTestMode {
        case .center:
            hitTest = .center
        case .overlap:
            hitTest = .overlap(minimumFraction: configuration.minimumOverlapFraction)
        }
        let insets = configuration.containerInsets
        return DragConfiguration(
            hitTest: hitTest,
            keepsItemInsideBounds: configuration.keepsItemsInsideContainer,
            boundsInsets: DragInsets(top: insets.top, left: insets.left, bottom: insets.bottom, right: insets.right),
            snapsBackOnMiss: configuration.snapsBackOnMiss
        )
    }

    /// The zones' frames right now, in the container's coordinate space.
    private func currentZones(in container: UIView) -> [DropZone] {
        zones.compactMap { zone in
            guard let view = zone.view else { return nil }
            return DropZone(
                id: zone.identifier,
                frame: view.convert(view.bounds, to: container),
                isEnabled: zone.isEnabled && !view.isHidden
            )
        }
    }

    private func pruneReleasedViews() {
        draggables.removeAll { $0.view == nil }
        zones.removeAll { $0.view == nil }
    }

    private func animate(_ changes: @escaping () -> Void) {
        let duration = configuration.animationDuration
        guard duration > 0 else {
            changes()
            return
        }
        UIView.animate(
            withDuration: duration,
            delay: 0,
            options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut],
            animations: changes
        )
    }
}
#endif
