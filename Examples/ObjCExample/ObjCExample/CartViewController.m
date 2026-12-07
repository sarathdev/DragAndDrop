#import "CartViewController.h"

@import DragAndDrop;

static NSString *const CartZone = @"cart";
static const CGFloat ItemSize = 64;

@interface CartViewController () <DNDDragDropDelegate>
// The controller holds its views weakly, so the view controller owns it.
@property (nonatomic, strong) DNDDragDropController *dragDrop;
@property (nonatomic, strong) NSMutableArray<UIImageView *> *itemViews;
@property (nonatomic, assign) BOOL itemsNeedPlacing;
@property (nonatomic, assign) NSInteger cartCount;
@property (nonatomic, strong) UILabel *instructionLabel;
@property (nonatomic, strong) UIImageView *cartView;
@property (nonatomic, strong) UILabel *cartLabel;
@property (nonatomic, strong) UIButton *resetButton;
@end

@implementation CartViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.itemViews = [NSMutableArray array];
    self.itemsNeedPlacing = YES;
    [self setUpStaticViews];

    self.dragDrop = [[DNDDragDropController alloc] initWithContainerView:self.view];
    self.dragDrop.delegate = self;
    [self.dragDrop addDropZoneView:self.cartView identifier:CartZone];

    [self addItems];
    [self updateCartLabel];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    // Keep dragged items out from under the status bar and home indicator.
    self.dragDrop.configuration.containerInsets = self.view.safeAreaInsets;

    if (self.itemsNeedPlacing && CGRectGetWidth(self.view.bounds) > 0) {
        [self placeItemsInARow];
        self.itemsNeedPlacing = NO;
    }
}

#pragma mark - Items

- (void)addItems {
    // SF Symbol names and the labels VoiceOver reads for them.
    NSArray<NSArray<NSString *> *> *catalogue = @[
        @[@"bag.fill", @"Bag"],
        @[@"gift.fill", @"Gift"],
        @[@"book.fill", @"Book"],
    ];
    UIImageSymbolConfiguration *symbolSize =
        [UIImageSymbolConfiguration configurationWithPointSize:28 weight:UIImageSymbolWeightMedium];

    for (NSArray<NSString *> *entry in catalogue) {
        UIImage *image = [UIImage systemImageNamed:entry[0] withConfiguration:symbolSize];
        UIImageView *itemView = [[UIImageView alloc] initWithImage:image];
        itemView.bounds = CGRectMake(0, 0, ItemSize, ItemSize);
        itemView.contentMode = UIViewContentModeCenter;
        itemView.tintColor = UIColor.systemIndigoColor;
        itemView.backgroundColor = UIColor.secondarySystemBackgroundColor;
        itemView.layer.cornerRadius = 14;

        // A drag is not possible with VoiceOver, so offer the same result
        // as a custom action.
        itemView.isAccessibilityElement = YES;
        itemView.accessibilityLabel = entry[1];
        __weak typeof(self) weakSelf = self;
        __weak UIImageView *weakItemView = itemView;
        UIAccessibilityCustomAction *addToCart =
            [[UIAccessibilityCustomAction alloc] initWithName:@"Add to cart"
                                                actionHandler:^BOOL(UIAccessibilityCustomAction *action) {
            UIImageView *strongItemView = weakItemView;
            if (weakSelf == nil || strongItemView == nil) {
                return NO;
            }
            return [weakSelf.dragDrop dropView:strongItemView inZoneWithIdentifier:CartZone];
        }];
        itemView.accessibilityCustomActions = @[addToCart];

        [self.view addSubview:itemView];
        [self.dragDrop addDraggableView:itemView];
        [self.itemViews addObject:itemView];
    }
}

- (void)placeItemsInARow {
    CGRect area = UIEdgeInsetsInsetRect(self.view.bounds, self.view.safeAreaInsets);
    CGFloat spacing = CGRectGetWidth(area) / (CGFloat)(self.itemViews.count + 1);
    [self.itemViews enumerateObjectsUsingBlock:^(UIImageView *itemView, NSUInteger index, BOOL *stop) {
        itemView.center = CGPointMake(CGRectGetMinX(area) + spacing * (CGFloat)(index + 1),
                                      CGRectGetMinY(area) + 140);
    }];
}

- (void)resetItems {
    for (UIImageView *itemView in self.itemViews) {
        [self.dragDrop removeDraggableView:itemView];
        [itemView removeFromSuperview];
    }
    [self.itemViews removeAllObjects];
    self.cartCount = 0;
    [self updateCartLabel];

    [self addItems];
    self.itemsNeedPlacing = YES;
    [self.view setNeedsLayout];
}

#pragma mark - Static views

- (void)setUpStaticViews {
    self.instructionLabel = [[UILabel alloc] init];
    self.instructionLabel.text = @"Drag an item into the cart";
    self.instructionLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    self.instructionLabel.adjustsFontForContentSizeCategory = YES;
    self.instructionLabel.textAlignment = NSTextAlignmentCenter;

    UIImageSymbolConfiguration *cartSize =
        [UIImageSymbolConfiguration configurationWithPointSize:44 weight:UIImageSymbolWeightRegular];
    self.cartView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"cart.fill"
                                                                withConfiguration:cartSize]];
    self.cartView.contentMode = UIViewContentModeCenter;
    self.cartView.tintColor = UIColor.systemGreenColor;
    self.cartView.backgroundColor = UIColor.secondarySystemBackgroundColor;
    self.cartView.layer.cornerRadius = 24;
    self.cartView.isAccessibilityElement = YES;
    self.cartView.accessibilityLabel = @"Cart";

    self.cartLabel = [[UILabel alloc] init];
    self.cartLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    self.cartLabel.adjustsFontForContentSizeCategory = YES;
    self.cartLabel.textColor = UIColor.secondaryLabelColor;
    self.cartLabel.textAlignment = NSTextAlignmentCenter;

    self.resetButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.resetButton setTitle:@"Reset" forState:UIControlStateNormal];
    [self.resetButton addTarget:self action:@selector(resetItems) forControlEvents:UIControlEventTouchUpInside];

    for (UIView *subview in @[self.instructionLabel, self.cartView, self.cartLabel, self.resetButton]) {
        subview.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:subview];
    }

    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.instructionLabel.topAnchor constraintEqualToAnchor:safeArea.topAnchor constant:24],
        [self.instructionLabel.leadingAnchor constraintEqualToAnchor:safeArea.leadingAnchor constant:16],
        [self.instructionLabel.trailingAnchor constraintEqualToAnchor:safeArea.trailingAnchor constant:-16],

        [self.resetButton.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor constant:-16],
        [self.resetButton.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],

        [self.cartLabel.bottomAnchor constraintEqualToAnchor:self.resetButton.topAnchor constant:-12],
        [self.cartLabel.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],

        [self.cartView.bottomAnchor constraintEqualToAnchor:self.cartLabel.topAnchor constant:-12],
        [self.cartView.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],
        [self.cartView.widthAnchor constraintEqualToConstant:120],
        [self.cartView.heightAnchor constraintEqualToConstant:120],
    ]];
}

- (void)updateCartLabel {
    self.cartLabel.text = self.cartCount == 1
        ? @"1 item in cart"
        : [NSString stringWithFormat:@"%ld items in cart", (long)self.cartCount];
    self.cartView.accessibilityValue = self.cartLabel.text;
}

- (void)setCartHighlighted:(BOOL)highlighted {
    [UIView animateWithDuration:0.15 animations:^{
        self.cartView.transform = highlighted ? CGAffineTransformMakeScale(1.15, 1.15) : CGAffineTransformIdentity;
        self.cartView.backgroundColor = highlighted
            ? [UIColor.systemGreenColor colorWithAlphaComponent:0.2]
            : UIColor.secondarySystemBackgroundColor;
    }];
}

#pragma mark - DNDDragDropDelegate

- (void)dragDropController:(DNDDragDropController *)controller view:(UIView *)view didEnterZone:(NSString *)identifier {
    [self setCartHighlighted:YES];
}

- (void)dragDropController:(DNDDragDropController *)controller view:(UIView *)view didExitZone:(NSString *)identifier {
    [self setCartHighlighted:NO];
}

- (void)dragDropController:(DNDDragDropController *)controller didDropView:(UIView *)view inZone:(NSString *)identifier {
    [self setCartHighlighted:NO];
    self.cartCount += 1;
    [self updateCartLabel];

    // The library leaves a dropped view where it landed. This app takes it
    // off screen, so it must also stop it being draggable.
    [controller removeDraggableView:view];
    [self.itemViews removeObject:(UIImageView *)view];
    [UIView animateWithDuration:0.2 animations:^{
        view.alpha = 0;
        view.transform = CGAffineTransformMakeScale(0.3, 0.3);
    } completion:^(BOOL finished) {
        [view removeFromSuperview];
    }];

    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, @"Added to cart");
}

@end
