// These tests are written in Objective-C on purpose. They compile only if
// the library's API is visible to Objective-C, so they guard the promise
// that legacy apps can use it.

#import <TargetConditionals.h>

#if TARGET_OS_IOS

@import XCTest;
@import UIKit;
@import DragAndDrop;

@interface DNDEventRecorder : NSObject <DNDDragDropDelegate>
@property (nonatomic, strong) NSMutableArray<NSString *> *events;
@property (nonatomic, assign) BOOL allowsDragging;
@end

@implementation DNDEventRecorder

- (instancetype)init {
    self = [super init];
    if (self) {
        _events = [NSMutableArray array];
        _allowsDragging = YES;
    }
    return self;
}

- (BOOL)dragDropController:(DNDDragDropController *)controller shouldBeginDraggingView:(UIView *)view {
    return self.allowsDragging;
}

- (void)dragDropController:(DNDDragDropController *)controller didDropView:(UIView *)view inZone:(NSString *)identifier {
    [self.events addObject:[@"drop:" stringByAppendingString:identifier]];
}

- (void)dragDropController:(DNDDragDropController *)controller didCancelDraggingView:(UIView *)view {
    [self.events addObject:@"cancel"];
}

@end

@interface DNDObjectiveCInteropTests : XCTestCase
@property (nonatomic, strong) UIView *container;
@property (nonatomic, strong) UIView *item;
@property (nonatomic, strong) UIView *cart;
@property (nonatomic, strong) DNDEventRecorder *recorder;
@property (nonatomic, strong) DNDDragDropController *controller;
@end

@implementation DNDObjectiveCInteropTests

- (void)setUp {
    [super setUp];
    self.container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 568)];
    self.item = [[UIView alloc] initWithFrame:CGRectMake(50, 200, 50, 50)];
    self.cart = [[UIView alloc] initWithFrame:CGRectMake(120, 400, 80, 80)];
    [self.container addSubview:self.cart];
    [self.container addSubview:self.item];

    DNDDragDropConfiguration *configuration = [[DNDDragDropConfiguration alloc] init];
    configuration.animationDuration = 0;

    self.recorder = [[DNDEventRecorder alloc] init];
    self.controller = [[DNDDragDropController alloc] initWithContainerView:self.container
                                                             configuration:configuration];
    self.controller.delegate = self.recorder;
    [self.controller addDraggableView:self.item];
    [self.controller addDropZoneView:self.cart identifier:@"cart"];
}

- (void)testConfigurationDefaultsAreReadableAndWritable {
    DNDDragDropConfiguration *configuration = [[DNDDragDropConfiguration alloc] init];

    XCTAssertEqual(configuration.hitTestMode, DNDDropHitTestModeCenter);
    XCTAssertEqualWithAccuracy(configuration.minimumOverlapFraction, 0.5, 0.0001);
    XCTAssertTrue(configuration.keepsItemsInsideContainer);
    XCTAssertTrue(configuration.snapsBackOnMiss);
    XCTAssertEqualWithAccuracy(configuration.liftScale, 1.1, 0.0001);
    XCTAssertEqualWithAccuracy(configuration.animationDuration, 0.25, 0.0001);

    configuration.hitTestMode = DNDDropHitTestModeOverlap;
    configuration.containerInsets = UIEdgeInsetsMake(60, 30, 0, 0);
    XCTAssertEqual(configuration.hitTestMode, DNDDropHitTestModeOverlap);
    XCTAssertEqualWithAccuracy(configuration.containerInsets.top, 60, 0.0001);
}

- (void)testConvenienceInitializerCreatesADefaultConfiguration {
    DNDDragDropController *controller = [[DNDDragDropController alloc] initWithContainerView:self.container];

    XCTAssertNotNil(controller.configuration);
    XCTAssertEqual(controller.containerView, self.container);
    XCTAssertFalse(controller.isDragging);
}

- (void)testViewsAndZonesCanBeRegisteredAndRemoved {
    XCTAssertEqualObjects(self.controller.draggableViews, @[self.item]);
    XCTAssertEqualObjects(self.controller.dropZoneIdentifiers, @[@"cart"]);
    XCTAssertTrue([self.controller isDraggableView:self.item]);
    XCTAssertTrue([self.controller isDropZoneEnabledForIdentifier:@"cart"]);
    XCTAssertEqual(self.item.gestureRecognizers.count, 1);

    [self.controller setDropZoneEnabled:NO forIdentifier:@"cart"];
    XCTAssertFalse([self.controller isDropZoneEnabledForIdentifier:@"cart"]);

    [self.controller removeDraggableView:self.item];
    [self.controller removeDropZoneWithIdentifier:@"cart"];
    XCTAssertEqual(self.controller.draggableViews.count, 0);
    XCTAssertEqual(self.controller.dropZoneIdentifiers.count, 0);
    XCTAssertEqual(self.item.gestureRecognizers.count, 0);
}

- (void)testDropNotifiesAnObjectiveCDelegate {
    BOOL dropped = [self.controller dropView:self.item inZoneWithIdentifier:@"cart"];

    XCTAssertTrue(dropped);
    XCTAssertEqualObjects(self.recorder.events, @[@"drop:cart"]);
    XCTAssertEqualWithAccuracy(self.item.center.x, 160, 0.0001);
    XCTAssertEqualWithAccuracy(self.item.center.y, 440, 0.0001);
}

- (void)testObjectiveCDelegateCanRefuseADrag {
    self.recorder.allowsDragging = NO;

    BOOL dropped = [self.controller dropView:self.item inZoneWithIdentifier:@"cart"];

    XCTAssertFalse(dropped);
    XCTAssertEqual(self.recorder.events.count, 0);
    XCTAssertEqualWithAccuracy(self.item.center.x, 75, 0.0001);
}

- (void)testRemoveAllIsCallable {
    [self.controller removeAll];

    XCTAssertEqual(self.controller.draggableViews.count, 0);
    XCTAssertEqual(self.controller.dropZoneIdentifiers.count, 0);
}

@end

#endif
