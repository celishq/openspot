import AppKit
import OpenspotCore

final class TileScroll: NSScrollView {
    let page: TilePage
    private var head: CGFloat = 0

    init(model: SpotsModel, shelf: TileShelf) {
        page = TilePage(model: model, shelf: shelf)
        super.init(frame: .zero)
        drawsBackground = false
        hasVerticalScroller = true
        autohidesScrollers = true
        contentView.postsBoundsChangedNotifications = true
        documentView = page
    }

    required init?(coder: NSCoder) {
        nil
    }

    func take(head next: CGFloat) {
        guard next != head else { return }
        head = next
        needsLayout = true
    }

    override func tile() {
        let more = max(0, head - (safeAreaInsets.top - additionalSafeAreaInsets.top))
        if more != additionalSafeAreaInsets.top { additionalSafeAreaInsets.top = more }
        super.tile()
        page.fit(width: contentView.bounds.width)
    }
}
