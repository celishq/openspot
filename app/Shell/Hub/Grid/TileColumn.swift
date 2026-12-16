import AppKit
import OpenspotCore

final class TileColumn: NSSplitViewController {
    let scroll: TileScroll
    private let foot: TileFoot
    private lazy var footHeight = foot.heightAnchor.constraint(equalToConstant: 0)

    init(model: SpotsModel, shelf: TileShelf) {
        scroll = TileScroll(model: model, shelf: shelf)
        foot = TileFoot(over: scroll)
        super.init(nibName: nil, bundle: nil)
        let grid = NSViewController()
        grid.view = scroll
        let bar = NSSplitViewItemAccessoryViewController()
        bar.view = foot
        bar.automaticallyAppliesContentInsets = false
        if #available(macOS 26.1, *) { bar.preferredScrollEdgeEffectStyle = .soft }
        let item = NSSplitViewItem(viewController: grid)
        item.addBottomAlignedAccessoryViewController(bar)
        addSplitViewItem(item)
        footHeight.isActive = true
    }

    required init?(coder: NSCoder) {
        nil
    }

    func take(head: CGFloat, foot: CGFloat) {
        scroll.take(head: head)
        if foot != footHeight.constant { footHeight.constant = foot }
    }
}
