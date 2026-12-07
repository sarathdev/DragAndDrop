#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest
@testable import DragAndDropCore

final class DragSessionTests: XCTestCase {
    private let bounds = CGRect(x: 0, y: 0, width: 320, height: 568)
    private let cart = DropZone(id: "cart", frame: CGRect(x: 120, y: 400, width: 80, height: 80))

    /// A 50×50 item centred at (75, 225), grabbed at its centre unless told otherwise.
    private func makeSession(grabbedAt touch: CGPoint = CGPoint(x: 75, y: 225)) -> DragSession {
        DragSession(itemFrame: CGRect(x: 50, y: 200, width: 50, height: 50), touchLocation: touch)
    }

    // MARK: Following the touch

    func testStartsAtTheItemsCentreWithNoZone() {
        let session = makeSession()

        XCTAssertEqual(session.originCenter, CGPoint(x: 75, y: 225))
        XCTAssertEqual(session.center, CGPoint(x: 75, y: 225))
        XCTAssertEqual(session.itemSize, CGSize(width: 50, height: 50))
        XCTAssertNil(session.currentZoneID)
    }

    func testItemFollowsTheTouch() {
        var session = makeSession()
        let update = session.move(to: CGPoint(x: 150, y: 300), in: bounds, zones: [])

        XCTAssertEqual(update.center, CGPoint(x: 150, y: 300))
        XCTAssertEqual(session.center, CGPoint(x: 150, y: 300))
        XCTAssertEqual(session.itemFrame, CGRect(x: 125, y: 275, width: 50, height: 50))
    }

    func testGrabOffsetIsKeptSoTheItemDoesNotJump() {
        // Grabbed 10 points right of and 20 points below the centre.
        var session = makeSession(grabbedAt: CGPoint(x: 85, y: 245))
        let update = session.move(to: CGPoint(x: 185, y: 345), in: bounds, zones: [])

        XCTAssertEqual(update.center, CGPoint(x: 175, y: 325))
    }

    func testANewSessionDoesNotInheritAnEarlierGrabOffset() {
        var first = makeSession(grabbedAt: CGPoint(x: 95, y: 245))
        _ = first.move(to: CGPoint(x: 200, y: 300), in: bounds, zones: [])

        var second = makeSession()
        let update = second.move(to: CGPoint(x: 200, y: 300), in: bounds, zones: [])

        XCTAssertEqual(update.center, CGPoint(x: 200, y: 300))
    }

    // MARK: Staying inside the container

    func testItemIsKeptInsideEachEdge() {
        var session = makeSession()

        XCTAssertEqual(session.move(to: CGPoint(x: -40, y: 300), in: bounds, zones: []).center.x, 25)
        XCTAssertEqual(session.move(to: CGPoint(x: 900, y: 300), in: bounds, zones: []).center.x, 295)
        XCTAssertEqual(session.move(to: CGPoint(x: 100, y: -40), in: bounds, zones: []).center.y, 25)
        XCTAssertEqual(session.move(to: CGPoint(x: 100, y: 900), in: bounds, zones: []).center.y, 543)
    }

    func testInsetsShrinkTheAllowedArea() {
        var session = makeSession()
        let configuration = DragConfiguration(
            boundsInsets: DragInsets(top: 60, left: 30, bottom: 10, right: 20)
        )

        let topLeft = session.move(to: CGPoint(x: -100, y: -100), in: bounds, zones: [], configuration: configuration)
        XCTAssertEqual(topLeft.center, CGPoint(x: 55, y: 85))

        let bottomRight = session.move(to: CGPoint(x: 999, y: 999), in: bounds, zones: [], configuration: configuration)
        XCTAssertEqual(bottomRight.center, CGPoint(x: 275, y: 533))
    }

    func testContainerOriginIsRespected() {
        var session = makeSession()
        let offsetBounds = CGRect(x: 100, y: 100, width: 200, height: 200)

        let update = session.move(to: CGPoint(x: 0, y: 0), in: offsetBounds, zones: [])

        XCTAssertEqual(update.center, CGPoint(x: 125, y: 125))
    }

    func testItemLargerThanTheContainerIsCentred() {
        var session = DragSession(
            itemFrame: CGRect(x: 0, y: 0, width: 400, height: 50),
            touchLocation: CGPoint(x: 200, y: 25)
        )
        let update = session.move(to: CGPoint(x: 10, y: 300), in: bounds, zones: [])

        XCTAssertEqual(update.center, CGPoint(x: 160, y: 300))
    }

    func testClampingCanBeTurnedOff() {
        var session = makeSession()
        let configuration = DragConfiguration(keepsItemInsideBounds: false)

        let update = session.move(to: CGPoint(x: -40, y: 900), in: bounds, zones: [], configuration: configuration)

        XCTAssertEqual(update.center, CGPoint(x: -40, y: 900))
    }

    // MARK: Entering and leaving zones

    func testReportsEnteringAndLeavingAZoneOnce() {
        var session = makeSession()

        let outside = session.move(to: CGPoint(x: 60, y: 300), in: bounds, zones: [cart])
        XCTAssertNil(outside.zoneID)
        XCTAssertNil(outside.enteredZoneID)
        XCTAssertNil(outside.exitedZoneID)

        let entered = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [cart])
        XCTAssertEqual(entered.zoneID, "cart")
        XCTAssertEqual(entered.enteredZoneID, "cart")
        XCTAssertNil(entered.exitedZoneID)
        XCTAssertEqual(session.currentZoneID, "cart")

        let stillInside = session.move(to: CGPoint(x: 165, y: 445), in: bounds, zones: [cart])
        XCTAssertEqual(stillInside.zoneID, "cart")
        XCTAssertNil(stillInside.enteredZoneID)
        XCTAssertNil(stillInside.exitedZoneID)

        let left = session.move(to: CGPoint(x: 60, y: 300), in: bounds, zones: [cart])
        XCTAssertNil(left.zoneID)
        XCTAssertNil(left.enteredZoneID)
        XCTAssertEqual(left.exitedZoneID, "cart")
        XCTAssertNil(session.currentZoneID)
    }

    func testMovingStraightFromOneZoneToAnotherReportsBoth() {
        let wishlist = DropZone(id: "wishlist", frame: CGRect(x: 200, y: 400, width: 80, height: 80))
        var session = makeSession()
        _ = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [cart, wishlist])

        let update = session.move(to: CGPoint(x: 240, y: 440), in: bounds, zones: [cart, wishlist])

        XCTAssertEqual(update.enteredZoneID, "wishlist")
        XCTAssertEqual(update.exitedZoneID, "cart")
    }

    // MARK: Hit-testing

    func testCentreModeNeedsTheCentreInsideNotJustACorner() {
        var session = makeSession()
        // The original app tested the item's top-left corner. Here the corner
        // (195, 475) is inside the cart but the centre (220, 500) is not, so
        // the item must not count as being over the zone.
        let update = session.move(to: CGPoint(x: 220, y: 500), in: bounds, zones: [cart])

        XCTAssertTrue(cart.frame.contains(session.itemFrame.origin))
        XCTAssertFalse(cart.frame.contains(update.center))
        XCTAssertNil(update.zoneID)
    }

    func testOverlapModeUsesTheCoveredFraction() {
        var session = makeSession()
        let half = DragConfiguration(hitTest: .overlap(minimumFraction: 0.5))

        // Item spans x 95...145, so 25 of its 50 points of width are inside
        // the cart (120...200) and it is fully inside vertically: 50 % overlap.
        let exactlyHalf = session.move(to: CGPoint(x: 120, y: 440), in: bounds, zones: [cart], configuration: half)
        XCTAssertEqual(exactlyHalf.zoneID, "cart")

        // One point further left leaves 24 of 50 inside: 48 % overlap.
        let underHalf = session.move(to: CGPoint(x: 119, y: 440), in: bounds, zones: [cart], configuration: half)
        XCTAssertNil(underHalf.zoneID)
    }

    func testOverlapModeWithZeroThresholdStillNeedsSomeOverlap() {
        var session = makeSession()
        let any = DragConfiguration(hitTest: .overlap(minimumFraction: 0))

        let touching = session.move(to: CGPoint(x: 100, y: 440), in: bounds, zones: [cart], configuration: any)
        XCTAssertEqual(touching.zoneID, "cart")

        let apart = session.move(to: CGPoint(x: 60, y: 300), in: bounds, zones: [cart], configuration: any)
        XCTAssertNil(apart.zoneID)
    }

    func testDisabledZonesAreIgnored() {
        var session = makeSession()
        let disabled = DropZone(id: "cart", frame: cart.frame, isEnabled: false)

        let update = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [disabled])

        XCTAssertNil(update.zoneID)
    }

    func testOverlappingZonesPreferTheOneCoveringMoreOfTheItem() {
        let small = DropZone(id: "small", frame: CGRect(x: 150, y: 430, width: 20, height: 20))
        let large = DropZone(id: "large", frame: CGRect(x: 100, y: 380, width: 120, height: 120))
        var session = makeSession()

        let update = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [small, large])

        XCTAssertEqual(update.zoneID, "large")
    }

    func testTiedZonesPreferTheFirstListed() {
        let first = DropZone(id: "first", frame: cart.frame)
        let second = DropZone(id: "second", frame: cart.frame)
        var session = makeSession()

        let update = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [first, second])

        XCTAssertEqual(update.zoneID, "first")
    }

    // MARK: Ending a drag

    func testReleasingOverAZoneDrops() {
        var session = makeSession()
        _ = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [cart])

        XCTAssertEqual(
            session.finish(zones: [cart]),
            .dropped(zoneID: "cart", center: CGPoint(x: 160, y: 440))
        )
    }

    func testReleasingOutsideSnapsBackToTheStart() {
        var session = makeSession()
        _ = session.move(to: CGPoint(x: 60, y: 300), in: bounds, zones: [cart])

        XCTAssertEqual(
            session.finish(zones: [cart]),
            .missed(restingCenter: CGPoint(x: 75, y: 225), snappedBack: true)
        )
    }

    func testReleasingOutsideStaysPutWhenSnapBackIsOff() {
        var session = makeSession()
        let configuration = DragConfiguration(snapsBackOnMiss: false)
        _ = session.move(to: CGPoint(x: 60, y: 300), in: bounds, zones: [cart], configuration: configuration)

        XCTAssertEqual(
            session.finish(zones: [cart], configuration: configuration),
            .missed(restingCenter: CGPoint(x: 60, y: 300), snappedBack: false)
        )
    }

    func testFinishUsesTheZonesItIsGiven() {
        var session = makeSession()
        _ = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [cart])

        // The zone was removed while the item was over it.
        XCTAssertEqual(
            session.finish(zones: []),
            .missed(restingCenter: CGPoint(x: 75, y: 225), snappedBack: true)
        )
    }

    func testFinishingWithoutMovingIsAMissAtTheStart() {
        let session = makeSession()

        XCTAssertEqual(
            session.finish(zones: [cart]),
            .missed(restingCenter: CGPoint(x: 75, y: 225), snappedBack: true)
        )
    }

    func testCancelAlwaysReturnsToTheStart() {
        var session = makeSession()
        _ = session.move(to: CGPoint(x: 160, y: 440), in: bounds, zones: [cart])

        XCTAssertEqual(
            session.cancel(),
            .missed(restingCenter: CGPoint(x: 75, y: 225), snappedBack: true)
        )
    }
}
