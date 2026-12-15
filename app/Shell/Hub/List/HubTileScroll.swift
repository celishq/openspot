import AppKit
import OpenspotCore

final class HubTileScroll: NSScrollView {
    let page: HubTilePage

    init(model: SpotsModel, shelf: HubTileShelf) {
        page = HubTilePage(model: model, shelf: shelf)
        super.init(frame: .zero)
        drawsBackground = false
        hasVerticalScroller = true
        autohidesScrollers = true
        automaticallyAdjustsContentInsets = false
        contentView.postsBoundsChangedNotifications = true
        documentView = page
    }

    required init?(coder: NSCoder) {
        nil
    }

    func take(foot: CGFloat) {
        guard foot != contentInsets.bottom else { return }
        contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: foot, right: 0)
        needsLayout = true
    }

    override func tile() {
        super.tile()
        page.fit(width: contentView.bounds.width)
    }
}
