# DragAndDrop

A small UIKit library for dragging views around a screen and dropping them on targets, such as dragging a product onto a cart. It is written in Swift and works from both Swift and Objective-C, so it can be added to a new app or to a legacy Objective-C codebase.

- [What it does](#what-it-does)
- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start: Swift](#quick-start-swift)
- [Quick start: Objective-C](#quick-start-objective-c)
- [Responding to events](#responding-to-events)
- [Configuration](#configuration)
- [Dropping without a drag, and accessibility](#dropping-without-a-drag-and-accessibility)
- [How it behaves](#how-it-behaves)
- [API reference](#api-reference)
- [Example apps](#example-apps)
- [Running the tests](#running-the-tests)
- [Limitations](#limitations)

## What it does

You give the library a container view, the views that can be dragged, and the views that act as drop zones. It then:

- moves a view with the user's finger, without the view jumping when it is picked up
- keeps the view inside the container, with optional margins
- tells you when the view moves onto or off a drop zone, so you can highlight the target
- tells you when the view is dropped on a zone
- returns the view to where it started when it is released anywhere else

The library moves views and reports events. What a drop means in your app (adding to a cart, reordering, deleting) is up to your delegate.

This is for dragging within one screen of your own app. It does not use the system drag and drop that moves content between apps.

## Requirements

- iOS 15 or later
- Xcode 15 or later (Swift tools 5.9). The example apps need Xcode 16 or later.
- UIKit

## Installation

DragAndDrop is distributed with Swift Package Manager. There is no tagged release yet, so depend on the `master` branch.

### In Xcode (Swift or Objective-C apps)

1. Choose **File > Add Package Dependencies…**
2. Enter `https://github.com/sarathdev/DragAndDrop.git`
3. Set **Dependency Rule** to **Branch** and enter `master`.
4. Add the **DragAndDrop** library to your app target.

### In a `Package.swift`

```swift
dependencies: [
    .package(url: "https://github.com/sarathdev/DragAndDrop.git", branch: "master"),
],
targets: [
    .target(name: "MyApp", dependencies: ["DragAndDrop"]),
]
```

### Extra step for Objective-C-only apps

The library is Swift code, so the app must link the Swift runtime. An app target with no Swift files of its own may fail to link with undefined `_swift_…` symbols. If that happens, add one empty Swift file to the app target (**File > New > File… > Swift File**). You can decline the bridging header Xcode offers. The Objective-C example app does this with `SwiftSupport.swift`.

Also check that **Enable Modules (C and Objective-C)** is set to **Yes** in the target's build settings, so `@import DragAndDrop;` works. It is on by default.

## Quick start: Swift

```swift
import DragAndDrop
import UIKit

final class CartViewController: UIViewController, DragDropDelegate {
    @IBOutlet private var productView: UIImageView!
    @IBOutlet private var cartView: UIImageView!

    // Keep a strong reference. The controller holds its views weakly.
    private var dragDrop: DragDropController!

    override func viewDidLoad() {
        super.viewDidLoad()

        dragDrop = DragDropController(containerView: view)
        dragDrop.delegate = self
        dragDrop.addDraggable(productView)
        dragDrop.addDropZone(cartView, identifier: "cart")
    }

    func dragDropController(_ controller: DragDropController, didDrop view: UIView, inZone identifier: String) {
        // The product was released over the cart.
    }
}
```

## Quick start: Objective-C

Every type has a `DND` prefix in Objective-C.

```objc
@import DragAndDrop;

@interface CartViewController () <DNDDragDropDelegate>
@property (nonatomic, weak) IBOutlet UIImageView *productView;
@property (nonatomic, weak) IBOutlet UIImageView *cartView;
// Keep a strong reference. The controller holds its views weakly.
@property (nonatomic, strong) DNDDragDropController *dragDrop;
@end

@implementation CartViewController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.dragDrop = [[DNDDragDropController alloc] initWithContainerView:self.view];
    self.dragDrop.delegate = self;
    [self.dragDrop addDraggableView:self.productView];
    [self.dragDrop addDropZoneView:self.cartView identifier:@"cart"];
}

- (void)dragDropController:(DNDDragDropController *)controller
               didDropView:(UIView *)view
                    inZone:(NSString *)identifier {
    // The product was released over the cart.
}

@end
```

## Responding to events

Set a delegate to hear about a drag. Every method is optional.

| Event | Swift | Objective-C selector |
|---|---|---|
| May this view be dragged? Return `false` to refuse. | `dragDropController(_:shouldBeginDragging:)` | `dragDropController:shouldBeginDraggingView:` |
| A view was picked up. | `dragDropController(_:didBeginDragging:)` | `dragDropController:didBeginDraggingView:` |
| A dragged view moved onto a zone. | `dragDropController(_:view:didEnterZone:)` | `dragDropController:view:didEnterZone:` |
| A dragged view moved off a zone. | `dragDropController(_:view:didExitZone:)` | `dragDropController:view:didExitZone:` |
| A view was released over a zone. | `dragDropController(_:didDrop:inZone:)` | `dragDropController:didDropView:inZone:` |
| A drag ended without a drop. | `dragDropController(_:didCancelDragging:)` | `dragDropController:didCancelDraggingView:` |

A successful drag produces: began, entered, dropped. A drag released outside every zone produces: began, cancelled. Entering and exiting are each reported once per crossing, so they suit highlighting:

```swift
func dragDropController(_ controller: DragDropController, view: UIView, didEnterZone identifier: String) {
    cartView.backgroundColor = .systemGreen
}

func dragDropController(_ controller: DragDropController, view: UIView, didExitZone identifier: String) {
    cartView.backgroundColor = .secondarySystemBackground
}
```

After a drop the library leaves the view where it was released. If your app removes the view, also stop it being draggable:

```swift
func dragDropController(_ controller: DragDropController, didDrop view: UIView, inZone identifier: String) {
    controller.removeDraggable(view)
    view.removeFromSuperview()
}
```

## Configuration

Change settings through `controller.configuration`. Changes take effect immediately, including during a drag.

| Property | Default | Meaning |
|---|---|---|
| `hitTestMode` | `.center` | How a view counts as being over a zone. `.center`: its centre is inside the zone. `.overlap`: enough of its area covers the zone. |
| `minimumOverlapFraction` | `0.5` | For `.overlap`, the fraction of the view's area (0 to 1) that must cover the zone. |
| `keepsItemsInsideContainer` | `true` | Whether a dragged view must stay wholly inside the container. |
| `containerInsets` | `.zero` | Extra margin inside the container that dragged views may not enter. |
| `snapsBackOnMiss` | `true` | Whether a view released outside every zone returns to where it started. When `false`, it stays where it was released. |
| `liftScale` | `1.1` | How much a view grows while dragged. `1` turns the effect off. |
| `animationDuration` | `0.25` | Length of the lift, settle and snap-back animations, in seconds. `0` applies changes immediately. |

Swift:

```swift
dragDrop.configuration.hitTestMode = .overlap
dragDrop.configuration.minimumOverlapFraction = 0.3
dragDrop.configuration.snapsBackOnMiss = false
```

Objective-C:

```objc
self.dragDrop.configuration.hitTestMode = DNDDropHitTestModeOverlap;
self.dragDrop.configuration.minimumOverlapFraction = 0.3;
self.dragDrop.configuration.snapsBackOnMiss = NO;
```

To keep dragged views clear of the status bar and home indicator, pass the safe area as insets once layout is known:

```swift
override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    dragDrop.configuration.containerInsets = view.safeAreaInsets
}
```

## Dropping without a drag, and accessibility

A drag gesture is not available to VoiceOver or Switch Control users. `drop(_:inZoneWithIdentifier:)` performs the same drop from code: the view moves to the centre of the zone and the delegate receives the drop. Offer it as an accessibility custom action so everyone can complete the task.

```swift
productView.isAccessibilityElement = true
productView.accessibilityLabel = "Running shoe"
productView.accessibilityCustomActions = [
    UIAccessibilityCustomAction(name: "Add to cart") { [weak self, weak productView] _ in
        guard let self, let productView else { return false }
        return self.dragDrop.drop(productView, inZoneWithIdentifier: "cart")
    },
]
```

```objc
BOOL dropped = [self.dragDrop dropView:self.productView inZoneWithIdentifier:@"cart"];
```

It returns `false`, and changes nothing, when the view is not draggable or is being dragged, when the zone is missing, disabled or hidden, or when the delegate refuses the drag.

## How it behaves

- **Coordinate spaces.** Draggable views and zones can sit anywhere in the container's view hierarchy, including inside nested views. They do not need to share a superview.
- **Layout changes.** Zones track their views' current frames, so rotation and Auto Layout updates are respected, even during a drag.
- **Hidden and disabled zones.** A zone whose view is hidden is not a target. `setDropZoneEnabled(_:forIdentifier:)` turns a zone off without removing it.
- **Overlapping zones.** When a view is over more than one zone, the zone covering more of the view wins. If they cover it equally, the one added first wins.
- **Image views.** `addDraggable(_:)` turns on `isUserInteractionEnabled`, which `UIImageView` has off by default.
- **Transforms.** A view's existing transform is restored when the drag ends. The lift effect is applied on top of it.
- **Ownership.** The controller holds the container, draggable views, zones and delegate weakly. Your code owns the controller. Call `removeAll()` before discarding a controller whose views stay on screen, so its gesture recognizers are detached.
- **Threading.** Use the controller on the main thread, like any UIKit object.

## API reference

### `DragDropController` (`DNDDragDropController`)

| Swift | Objective-C | Purpose |
|---|---|---|
| `init(containerView:)` | `initWithContainerView:` | Creates a controller with default settings. |
| `init(containerView:configuration:)` | `initWithContainerView:configuration:` | Creates a controller with your settings. |
| `containerView` | `containerView` | The view dragged views are confined to. Read-only. |
| `delegate` | `delegate` | Receives drag events. |
| `configuration` | `configuration` | The settings in use. |
| `addDraggable(_:)` | `addDraggableView:` | Makes a view draggable. Adding it twice has no effect. |
| `removeDraggable(_:)` | `removeDraggableView:` | Stops a view being draggable and cancels its drag. |
| `isDraggable(_:)` | `isDraggableView:` | Whether a view is currently draggable. |
| `draggableViews` | `draggableViews` | The draggable views, in the order added. |
| `addDropZone(_:identifier:)` | `addDropZoneView:identifier:` | Makes a view a drop zone. Reusing an identifier replaces the zone. |
| `removeDropZone(withIdentifier:)` | `removeDropZoneWithIdentifier:` | Removes a zone. |
| `setDropZoneEnabled(_:forIdentifier:)` | `setDropZoneEnabled:forIdentifier:` | Turns a zone on or off. |
| `isDropZoneEnabled(forIdentifier:)` | `isDropZoneEnabledForIdentifier:` | Whether a zone exists and is enabled. |
| `dropZoneIdentifiers` | `dropZoneIdentifiers` | The zone identifiers, in the order added. |
| `isDragging` | `isDragging` | Whether any view is being dragged. |
| `drop(_:inZoneWithIdentifier:)` | `dropView:inZoneWithIdentifier:` | Drops a view on a zone from code. |
| `removeAll()` | `removeAll` | Cancels drags and removes every draggable view and zone. |

### Other types

| Swift | Objective-C | Purpose |
|---|---|---|
| `DragDropDelegate` | `DNDDragDropDelegate` | The event protocol described in [Responding to events](#responding-to-events). |
| `DragDropConfiguration` | `DNDDragDropConfiguration` | The settings described in [Configuration](#configuration). |
| `DropHitTestMode.center`, `.overlap` | `DNDDropHitTestModeCenter`, `DNDDropHitTestModeOverlap` | The hit-testing modes. |

## Example apps

Two apps in `Examples/` show the same add-to-cart screen, one in each language. Both use the package from this checkout, use SF Symbols for artwork, and include the VoiceOver custom action.

Open `Examples/Examples.xcworkspace`. It contains both apps:

| Scheme | Language | Start reading at |
|---|---|---|
| `SwiftExample` | Swift | `SwiftExample/CartViewController.swift` |
| `ObjCExample` | Objective-C | `ObjCExample/CartViewController.m`, plus the empty `SwiftSupport.swift` described under [Installation](#installation) |

Pick a scheme and an iPhone simulator, then run. To run on a device, set your team under **Signing & Capabilities**.

Use the workspace rather than opening the two `.xcodeproj` files separately. Both apps use the package from this checkout, and Xcode can load a local package in only one window at a time. The second window reports "Missing package product 'DragAndDrop'".

## Running the tests

```sh
swift test             # the drag rules only; runs on macOS
Scripts/test-ios.sh    # everything, on an iPhone simulator
```

UIKit does not exist on macOS, so `swift test` covers only the `DragAndDropCore` target. `Scripts/test-ios.sh` picks an available iPhone simulator and runs all three test targets:

- `DragAndDropCoreTests`: the geometry and drag rules.
- `DragAndDropTests`: the UIKit controller.
- `DragAndDropObjCTests`: written in Objective-C, to prove the API is usable from it.

## Limitations

- **Within one app only.** No system drag and drop between apps, and no drag previews.
- **UIKit only.** There are no SwiftUI modifiers. In SwiftUI, wrap a UIKit view with `UIViewRepresentable`.
- **Swift Package Manager only.** There is no CocoaPods podspec or Carthage support.
- **iOS only.** macOS, tvOS, watchOS and visionOS are not supported.
- **No reordering.** The library reports drops; it does not rearrange lists or collection views.
