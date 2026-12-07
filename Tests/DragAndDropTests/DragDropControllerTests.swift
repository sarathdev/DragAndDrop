#if canImport(UIKit)
import UIKit
import XCTest
@testable import DragAndDrop

@MainActor
private final class Recorder: NSObject, DragDropDelegate {
    var events: [String] = []
    var allowsDragging = true

    func dragDropController(_ controller: DragDropController, shouldBeginDragging view: UIView) -> Bool {
        allowsDragging
    }

    func dragDropController(_ controller: DragDropController, didBeginDragging view: UIView) {
        events.append("begin")
    }

    func dragDropController(_ controller: DragDropController, view: UIView, didEnterZone identifier: String) {
        events.append("enter:\(identifier)")
    }

    func dragDropController(_ controller: DragDropController, view: UIView, didExitZone identifier: String) {
        events.append("exit:\(identifier)")
    }

    func dragDropController(_ controller: DragDropController, didDrop view: UIView, inZone identifier: String) {
        events.append("drop:\(identifier)")
    }

    func dragDropController(_ controller: DragDropController, didCancelDragging view: UIView) {
        events.append("cancel")
    }
}

/// A 320×568 container holding a 50×50 item centred at (75, 225) and an
/// 80×80 cart centred at (160, 440). Animations are off so results are
/// immediate.
@MainActor
private struct Fixture {
    let container = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 568))
    let item = UIView(frame: CGRect(x: 50, y: 200, width: 50, height: 50))
    let cart = UIView(frame: CGRect(x: 120, y: 400, width: 80, height: 80))
    let recorder = Recorder()
    let controller: DragDropController

    init() {
        container.addSubview(cart)
        container.addSubview(item)
        controller = DragDropController(containerView: container)
        controller.configuration.animationDuration = 0
        controller.delegate = recorder
        controller.addDraggable(item)
        controller.addDropZone(cart, identifier: "cart")
    }

    /// Picks the item up at its centre, moves it, and lets go.
    func drag(to point: CGPoint) {
        controller.beginDrag(of: item, at: CGPoint(x: 75, y: 225))
        controller.moveDrag(of: item, to: point)
        controller.endDrag(of: item)
    }
}

@MainActor
final class DragDropControllerTests: XCTestCase {
    private let start = CGPoint(x: 75, y: 225)
    private let overCart = CGPoint(x: 160, y: 440)
    private let nowhere = CGPoint(x: 60, y: 320)

    // MARK: Registering views

    func testAddingADraggableAttachesOnePanRecognizerAndEnablesInteraction() {
        let fixture = Fixture()
        let imageView = UIImageView(frame: CGRect(x: 0, y: 0, width: 40, height: 40))
        fixture.container.addSubview(imageView)
        XCTAssertFalse(imageView.isUserInteractionEnabled)

        fixture.controller.addDraggable(imageView)
        fixture.controller.addDraggable(imageView)

        XCTAssertTrue(imageView.isUserInteractionEnabled)
        XCTAssertEqual(imageView.gestureRecognizers?.count, 1)
        XCTAssertTrue(imageView.gestureRecognizers?.first is UIPanGestureRecognizer)
        XCTAssertEqual(fixture.controller.draggableViews, [fixture.item, imageView])
    }

    func testRemovingADraggableDetachesItsRecognizer() {
        let fixture = Fixture()

        fixture.controller.removeDraggable(fixture.item)

        XCTAssertEqual(fixture.item.gestureRecognizers ?? [], [])
        XCTAssertFalse(fixture.controller.isDraggable(fixture.item))
        XCTAssertFalse(fixture.controller.beginDrag(of: fixture.item, at: start))
    }

    func testDropZonesAreListedReplacedAndRemovedByIdentifier() {
        let fixture = Fixture()
        let wishlist = UIView(frame: CGRect(x: 220, y: 400, width: 80, height: 80))
        let replacement = UIView(frame: CGRect(x: 0, y: 0, width: 80, height: 80))
        fixture.container.addSubview(wishlist)
        fixture.container.addSubview(replacement)

        fixture.controller.addDropZone(wishlist, identifier: "wishlist")
        XCTAssertEqual(fixture.controller.dropZoneIdentifiers, ["cart", "wishlist"])

        fixture.controller.addDropZone(replacement, identifier: "cart")
        XCTAssertEqual(fixture.controller.dropZoneIdentifiers, ["wishlist", "cart"])

        fixture.controller.removeDropZone(withIdentifier: "wishlist")
        XCTAssertEqual(fixture.controller.dropZoneIdentifiers, ["cart"])
    }

    func testRemoveAllClearsEverything() {
        let fixture = Fixture()
        fixture.controller.beginDrag(of: fixture.item, at: start)

        fixture.controller.removeAll()

        XCTAssertEqual(fixture.controller.draggableViews, [])
        XCTAssertEqual(fixture.controller.dropZoneIdentifiers, [])
        XCTAssertFalse(fixture.controller.isDragging)
        XCTAssertEqual(fixture.item.gestureRecognizers ?? [], [])
    }

    // MARK: Dropping

    func testDraggingOntoAZoneDropsThere() {
        let fixture = Fixture()

        fixture.drag(to: overCart)

        XCTAssertEqual(fixture.item.center, overCart)
        XCTAssertEqual(fixture.recorder.events, ["begin", "enter:cart", "drop:cart"])
        XCTAssertFalse(fixture.controller.isDragging)
    }

    func testReleasingOutsideSnapsBack() {
        let fixture = Fixture()

        fixture.drag(to: nowhere)

        XCTAssertEqual(fixture.item.center, start)
        XCTAssertEqual(fixture.recorder.events, ["begin", "cancel"])
    }

    func testReleasingOutsideStaysPutWhenSnapBackIsOff() {
        let fixture = Fixture()
        fixture.controller.configuration.snapsBackOnMiss = false

        fixture.drag(to: nowhere)

        XCTAssertEqual(fixture.item.center, nowhere)
        XCTAssertEqual(fixture.recorder.events, ["begin", "cancel"])
    }

    func testLeavingAZoneIsReported() {
        let fixture = Fixture()
        fixture.controller.beginDrag(of: fixture.item, at: start)
        fixture.controller.moveDrag(of: fixture.item, to: overCart)
        fixture.controller.moveDrag(of: fixture.item, to: nowhere)
        fixture.controller.endDrag(of: fixture.item)

        XCTAssertEqual(fixture.recorder.events, ["begin", "enter:cart", "exit:cart", "cancel"])
    }

    func testCancellingReturnsTheViewToItsStart() {
        let fixture = Fixture()
        fixture.controller.beginDrag(of: fixture.item, at: start)
        fixture.controller.moveDrag(of: fixture.item, to: overCart)

        fixture.controller.cancelDrag(of: fixture.item)

        XCTAssertEqual(fixture.item.center, start)
        XCTAssertEqual(fixture.recorder.events, ["begin", "enter:cart", "cancel"])
    }

    func testRemovingADraggableMidDragCancelsTheDrag() {
        let fixture = Fixture()
        fixture.controller.beginDrag(of: fixture.item, at: start)
        fixture.controller.moveDrag(of: fixture.item, to: overCart)

        fixture.controller.removeDraggable(fixture.item)

        XCTAssertEqual(fixture.item.center, start)
        XCTAssertEqual(fixture.item.transform, .identity)
        XCTAssertFalse(fixture.controller.isDragging)
    }

    // MARK: Configuration

    func testViewIsKeptInsideTheContainer() {
        let fixture = Fixture()
        fixture.controller.beginDrag(of: fixture.item, at: start)

        fixture.controller.moveDrag(of: fixture.item, to: CGPoint(x: -100, y: 900))

        XCTAssertEqual(fixture.item.center, CGPoint(x: 25, y: 543))
    }

    func testContainerInsetsAreHonoured() {
        let fixture = Fixture()
        fixture.controller.configuration.containerInsets = UIEdgeInsets(top: 60, left: 30, bottom: 0, right: 0)
        fixture.controller.beginDrag(of: fixture.item, at: start)

        fixture.controller.moveDrag(of: fixture.item, to: CGPoint(x: -100, y: -100))

        XCTAssertEqual(fixture.item.center, CGPoint(x: 55, y: 85))
    }

    func testOverlapModeDropsOnPartialCoverage() {
        let fixture = Fixture()
        fixture.controller.configuration.hitTestMode = .overlap
        fixture.controller.configuration.minimumOverlapFraction = 0.5

        // Half of the item's width is inside the cart; its centre is on the edge.
        fixture.drag(to: CGPoint(x: 120, y: 440))

        XCTAssertEqual(fixture.recorder.events, ["begin", "enter:cart", "drop:cart"])
    }

    func testViewGrowsWhileDraggedAndRecoversAfterwards() {
        let fixture = Fixture()
        fixture.controller.configuration.liftScale = 1.2

        fixture.controller.beginDrag(of: fixture.item, at: start)
        XCTAssertEqual(fixture.item.transform, CGAffineTransform(scaleX: 1.2, y: 1.2))

        fixture.controller.moveDrag(of: fixture.item, to: overCart)
        fixture.controller.endDrag(of: fixture.item)
        XCTAssertEqual(fixture.item.transform, .identity)
    }

    func testDelegateCanRefuseADrag() {
        let fixture = Fixture()
        fixture.recorder.allowsDragging = false

        XCTAssertFalse(fixture.controller.beginDrag(of: fixture.item, at: start))
        fixture.controller.moveDrag(of: fixture.item, to: overCart)
        fixture.controller.endDrag(of: fixture.item)

        XCTAssertEqual(fixture.item.center, start)
        XCTAssertEqual(fixture.recorder.events, [])
    }

    func testDisabledAndHiddenZonesAreNotTargets() {
        let disabled = Fixture()
        disabled.controller.setDropZoneEnabled(false, forIdentifier: "cart")
        XCTAssertFalse(disabled.controller.isDropZoneEnabled(forIdentifier: "cart"))
        disabled.drag(to: overCart)
        XCTAssertEqual(disabled.recorder.events, ["begin", "cancel"])

        let hidden = Fixture()
        hidden.cart.isHidden = true
        hidden.drag(to: overCart)
        XCTAssertEqual(hidden.recorder.events, ["begin", "cancel"])
    }

    // MARK: Coordinate spaces

    func testZoneInsideANestedViewIsHitInContainerCoordinates() {
        let fixture = Fixture()
        let panel = UIView(frame: CGRect(x: 200, y: 100, width: 100, height: 100))
        let nestedZone = UIView(frame: CGRect(x: 10, y: 10, width: 80, height: 80))
        panel.addSubview(nestedZone)
        fixture.container.addSubview(panel)
        fixture.controller.addDropZone(nestedZone, identifier: "nested")

        // The nested zone's centre is (250, 150) in the container.
        fixture.drag(to: CGPoint(x: 250, y: 150))

        XCTAssertEqual(fixture.recorder.events, ["begin", "enter:nested", "drop:nested"])
    }

    func testDraggableInsideANestedViewMovesInItsOwnCoordinates() {
        let fixture = Fixture()
        let panel = UIView(frame: CGRect(x: 100, y: 100, width: 200, height: 200))
        let nestedItem = UIView(frame: CGRect(x: 0, y: 0, width: 50, height: 50))
        panel.addSubview(nestedItem)
        fixture.container.addSubview(panel)
        fixture.controller.addDraggable(nestedItem)

        // The nested item's centre is (125, 125) in the container.
        fixture.controller.beginDrag(of: nestedItem, at: CGPoint(x: 125, y: 125))
        fixture.controller.moveDrag(of: nestedItem, to: overCart)
        fixture.controller.endDrag(of: nestedItem)

        XCTAssertEqual(nestedItem.center, CGPoint(x: 60, y: 340))
        XCTAssertEqual(fixture.recorder.events, ["begin", "enter:cart", "drop:cart"])
    }

    // MARK: Dropping without a gesture

    func testProgrammaticDropMovesTheViewToTheZoneCentre() {
        let fixture = Fixture()

        XCTAssertTrue(fixture.controller.drop(fixture.item, inZoneWithIdentifier: "cart"))

        XCTAssertEqual(fixture.item.center, overCart)
        XCTAssertEqual(fixture.recorder.events, ["drop:cart"])
    }

    func testProgrammaticDropFailsWithoutSideEffects() {
        let fixture = Fixture()
        let stranger = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        fixture.container.addSubview(stranger)

        XCTAssertFalse(fixture.controller.drop(fixture.item, inZoneWithIdentifier: "missing"))
        XCTAssertFalse(fixture.controller.drop(stranger, inZoneWithIdentifier: "cart"))

        fixture.controller.setDropZoneEnabled(false, forIdentifier: "cart")
        XCTAssertFalse(fixture.controller.drop(fixture.item, inZoneWithIdentifier: "cart"))

        XCTAssertEqual(fixture.item.center, start)
        XCTAssertEqual(fixture.recorder.events, [])
    }
}
#endif
