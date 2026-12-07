import DragAndDrop
import UIKit

/// Drag any of the three items onto the cart to add it.
final class CartViewController: UIViewController {
    private static let cartZone = "cart"
    private static let itemSize: CGFloat = 64

    /// SF Symbol names and the labels VoiceOver reads for them.
    private let catalogue: [(symbol: String, name: String)] = [
        ("bag.fill", "Bag"),
        ("gift.fill", "Gift"),
        ("book.fill", "Book"),
    ]

    // The controller holds its views weakly, so the view controller owns it.
    private var dragDrop: DragDropController!
    private var itemViews: [UIImageView] = []
    private var itemsNeedPlacing = true
    private var cartCount = 0

    private let instructionLabel = UILabel()
    private let cartView = UIImageView()
    private let cartLabel = UILabel()
    private let resetButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        setUpStaticViews()

        dragDrop = DragDropController(containerView: view)
        dragDrop.delegate = self
        dragDrop.addDropZone(cartView, identifier: Self.cartZone)

        addItems()
        updateCartLabel()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Keep dragged items out from under the status bar and home indicator.
        dragDrop.configuration.containerInsets = view.safeAreaInsets

        if itemsNeedPlacing, view.bounds.width > 0 {
            placeItemsInARow()
            itemsNeedPlacing = false
        }
    }

    // MARK: - Items

    private func addItems() {
        let symbolSize = UIImage.SymbolConfiguration(pointSize: 28, weight: .medium)
        for entry in catalogue {
            let itemView = UIImageView(image: UIImage(systemName: entry.symbol, withConfiguration: symbolSize))
            itemView.bounds = CGRect(x: 0, y: 0, width: Self.itemSize, height: Self.itemSize)
            itemView.contentMode = .center
            itemView.tintColor = .systemIndigo
            itemView.backgroundColor = .secondarySystemBackground
            itemView.layer.cornerRadius = 14

            // A drag is not possible with VoiceOver, so offer the same
            // result as a custom action.
            itemView.isAccessibilityElement = true
            itemView.accessibilityLabel = entry.name
            itemView.accessibilityCustomActions = [
                UIAccessibilityCustomAction(name: "Add to cart") { [weak self, weak itemView] _ in
                    guard let self, let itemView else { return false }
                    return self.dragDrop.drop(itemView, inZoneWithIdentifier: Self.cartZone)
                },
            ]

            view.addSubview(itemView)
            dragDrop.addDraggable(itemView)
            itemViews.append(itemView)
        }
    }

    private func placeItemsInARow() {
        let area = view.bounds.inset(by: view.safeAreaInsets)
        let spacing = area.width / CGFloat(itemViews.count + 1)
        for (index, itemView) in itemViews.enumerated() {
            itemView.center = CGPoint(
                x: area.minX + spacing * CGFloat(index + 1),
                y: area.minY + 140
            )
        }
    }

    @objc private func resetItems() {
        for itemView in itemViews {
            dragDrop.removeDraggable(itemView)
            itemView.removeFromSuperview()
        }
        itemViews.removeAll()
        cartCount = 0
        updateCartLabel()

        addItems()
        itemsNeedPlacing = true
        view.setNeedsLayout()
    }

    // MARK: - Static views

    private func setUpStaticViews() {
        instructionLabel.text = "Drag an item into the cart"
        instructionLabel.font = .preferredFont(forTextStyle: .headline)
        instructionLabel.adjustsFontForContentSizeCategory = true
        instructionLabel.textAlignment = .center

        cartView.image = UIImage(
            systemName: "cart.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 44, weight: .regular)
        )
        cartView.contentMode = .center
        cartView.tintColor = .systemGreen
        cartView.backgroundColor = .secondarySystemBackground
        cartView.layer.cornerRadius = 24
        cartView.isAccessibilityElement = true
        cartView.accessibilityLabel = "Cart"

        cartLabel.font = .preferredFont(forTextStyle: .subheadline)
        cartLabel.adjustsFontForContentSizeCategory = true
        cartLabel.textColor = .secondaryLabel
        cartLabel.textAlignment = .center

        resetButton.setTitle("Reset", for: .normal)
        resetButton.addTarget(self, action: #selector(resetItems), for: .touchUpInside)

        for subview in [instructionLabel, cartView, cartLabel, resetButton] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }

        let safeArea = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            instructionLabel.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 24),
            instructionLabel.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 16),
            instructionLabel.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -16),

            resetButton.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -16),
            resetButton.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),

            cartLabel.bottomAnchor.constraint(equalTo: resetButton.topAnchor, constant: -12),
            cartLabel.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),

            cartView.bottomAnchor.constraint(equalTo: cartLabel.topAnchor, constant: -12),
            cartView.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
            cartView.widthAnchor.constraint(equalToConstant: 120),
            cartView.heightAnchor.constraint(equalToConstant: 120),
        ])
    }

    private func updateCartLabel() {
        cartLabel.text = cartCount == 1 ? "1 item in cart" : "\(cartCount) items in cart"
        cartView.accessibilityValue = cartLabel.text
    }

    private func setCartHighlighted(_ isHighlighted: Bool) {
        UIView.animate(withDuration: 0.15) {
            self.cartView.transform = isHighlighted ? CGAffineTransform(scaleX: 1.15, y: 1.15) : .identity
            self.cartView.backgroundColor = isHighlighted ? .systemGreen.withAlphaComponent(0.2) : .secondarySystemBackground
        }
    }
}

// MARK: - DragDropDelegate

extension CartViewController: DragDropDelegate {
    func dragDropController(_ controller: DragDropController, view: UIView, didEnterZone identifier: String) {
        setCartHighlighted(true)
    }

    func dragDropController(_ controller: DragDropController, view: UIView, didExitZone identifier: String) {
        setCartHighlighted(false)
    }

    func dragDropController(_ controller: DragDropController, didDrop view: UIView, inZone identifier: String) {
        setCartHighlighted(false)
        cartCount += 1
        updateCartLabel()

        // The library leaves a dropped view where it landed. This app takes
        // it off screen, so it must also stop it being draggable.
        controller.removeDraggable(view)
        itemViews.removeAll { $0 === view }
        UIView.animate(withDuration: 0.2, animations: {
            view.alpha = 0
            view.transform = CGAffineTransform(scaleX: 0.3, y: 0.3)
        }, completion: { _ in
            view.removeFromSuperview()
        })

        UIAccessibility.post(notification: .announcement, argument: "Added to cart")
    }
}
