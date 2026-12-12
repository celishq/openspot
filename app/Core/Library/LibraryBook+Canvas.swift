import Foundation

extension LibraryBook {
    public var scale: CGFloat {
        canvas.scale
    }

    public var isPaneShown: Bool {
        shownColumns.isPaneShown
    }

    public var split: LibrarySplit {
        var columns = shownColumns
        columns.list = keptColumns.list
        return columns.split(in: place.width)
    }

    var isPlaced: Bool {
        !place.content.isEmpty
    }

    public var dockFrame: DockFrame {
        place.dock(on: canvas)
    }

    func take(_ next: LibraryColumns) {
        paneMotion = nil
        lay(next)
    }

    func keep(list width: CGFloat) {
        guard paneMotion == nil, width > 0 else { return }
        keptColumns.list = width
    }

    func keep(pane width: CGFloat) {
        guard paneMotion == nil, isPaneShown, width > 0 else { return }
        keptColumns.pane = width
    }

    func keep(canvas pane: CGRect) {
        guard paneMotion == nil, isPaneShown, pane.width > 0, pane.height > 0 else { return }
        place.view = pane
        lay(LibraryCanvas(pane: pane.size, zoom: keptColumns.zoom))
    }

    func fitCanvas() {
        lay(LibraryCanvas(pane: canvas.pane, zoom: keptColumns.zoom))
    }

    func zoom(_ zoom: LibraryZoom) {
        keptColumns.zoom = zoom
        fitCanvas()
    }

    private func lay(_ next: LibraryCanvas) {
        let isScaled = next.scale != scale
        if next != canvas { canvas = next }
        guard isScaled else { return }
        keep(panelCorner: place.corner)
    }

    func paneHolds(_ point: CGPoint) -> Bool {
        place.view.isEmpty || place.view.contains(CGPoint(x: panelOrigin.x + point.x * scale, y: panelOrigin.y + point.y * scale))
    }

    public func panelPoint(of point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - panelOrigin.x) / scale, y: (point.y - panelOrigin.y) / scale)
    }

    func showPane(_ isShown: Bool) -> Int {
        paneMotions += 1
        paneMotion = paneMotions
        var next = keptColumns
        next.isPaneShown = isShown
        lay(next)
        if isShown, !arePaneToolsShown { arePaneToolsShown = true }
        return paneMotions
    }

    func settlePane(_ motion: Int? = nil) {
        guard motion == nil || motion == paneMotion else { return }
        paneMotion = nil
        if !isPaneShown, arePaneToolsShown { arePaneToolsShown = false }
        keep(panelCorner: place.corner)
    }

    private func lay(_ next: LibraryColumns) {
        keptColumns = next
        if next.zoom != canvas.zoom { fitCanvas() }
        if next != shownColumns { shownColumns = next }
    }

    func keep(window content: CGRect) {
        place.content = content
    }

    func keep(panelCorner corner: CGPoint) {
        place.corner = corner
        guard paneMotion == nil else { return }
        let origin = place.origin(at: scale)
        if origin != panelOrigin { panelOrigin = origin }
    }

    func showList(_ isShown: Bool) -> Int {
        listMotions += 1
        if isShown != isListShown { isListShown = isShown }
        if isShown, !areListToolsShown { areListToolsShown = true }
        return listMotions
    }

    func settleList(_ motion: Int) {
        guard motion == listMotions, !isListShown, areListToolsShown else { return }
        areListToolsShown = false
    }

    public func dropArea(in content: CGSize) -> CGRect {
        let columns = CGRect(x: 0, y: 0, width: max(content.width - shownColumns.shownPane, 0), height: content.height)
        return columns.insetBy(dx: SpotTokens.libraryRowPadding, dy: SpotTokens.libraryRowPadding)
    }

    public var bounds: CGRect? {
        keptBounds.map(onPanel)
    }

    func row(at point: CGPoint) -> String? {
        let inWindow = CGPoint(x: point.x + panelOrigin.x, y: point.y + panelOrigin.y)
        return items.first { rows[$0.id]?.contains(inWindow) == true }?.id
    }

    func rect(ofRow id: String) -> CGRect? {
        rows[id].map(onPanel)
    }

    func toolbarFoot(at click: CGPoint) -> CGRect {
        CGRect(x: click.x, y: -panelOrigin.y, width: 0, height: SpotTokens.libraryToolbar)
    }

    private func onPanel(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -panelOrigin.x, dy: -panelOrigin.y)
    }
}
