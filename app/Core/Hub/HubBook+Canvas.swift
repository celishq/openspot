import Foundation

extension HubBook {
    public var scale: CGFloat {
        canvas.scale
    }

    public var isPaneShown: Bool {
        shownColumns.isPaneShown
    }

    public var split: HubSplit {
        var columns = shownColumns
        columns.list = keptColumns.list
        return columns.split(in: windowWidth)
    }

    var windowWidth: CGFloat {
        windowContent.isEmpty ? SpotTokens.hubWindowSize.width : windowContent.width
    }

    var isPlaced: Bool {
        !windowContent.isEmpty
    }

    func take(_ next: HubColumns) {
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
        paneFrame = pane
        lay(HubCanvas(pane: pane.size, panel: SpotTokens.hubPanelSize(rows: panelRows), zoom: keptColumns.zoom))
    }

    func fitCanvas() {
        lay(HubCanvas(pane: canvas.pane, panel: SpotTokens.hubPanelSize(rows: panelRows), zoom: keptColumns.zoom))
    }

    func take(panelRows rows: Int) {
        guard rows != panelRows else { return }
        panelRows = rows
        fitCanvas()
    }

    func zoom(_ zoom: HubZoom) {
        keptColumns.zoom = zoom
        fitCanvas()
    }

    private func lay(_ next: HubCanvas) {
        let isScaled = next.scale != scale
        if next != canvas { canvas = next }
        guard isScaled else { return }
        keep(panelCorner: panelCorner)
    }

    func paneHolds(_ point: CGPoint) -> Bool {
        paneFrame.isEmpty || paneFrame.contains(CGPoint(x: panelOrigin.x + point.x * scale, y: panelOrigin.y + point.y * scale))
    }

    func dropHolds(_ point: CGPoint) -> Bool {
        panelOrigin.x + point.x * scale < dropArea(in: CGSize(width: windowWidth, height: windowContent.height)).maxX
    }

    public func panelPoint(of point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - panelOrigin.x) / scale, y: (point.y - panelOrigin.y) / scale)
    }

    func panelRect(of rect: CGRect) -> CGRect {
        CGRect(origin: panelPoint(of: rect.origin), size: CGSize(width: rect.width / scale, height: rect.height / scale))
    }

    func showPane(_ isShown: Bool) -> Int {
        paneMotions += 1
        paneMotion = paneMotions
        var next = keptColumns
        next.isPaneShown = isShown
        lay(next)
        return paneMotions
    }

    func settlePane(_ motion: Int? = nil) {
        guard motion == nil || motion == paneMotion else { return }
        paneMotion = nil
        keep(panelCorner: panelCorner)
    }

    private func lay(_ next: HubColumns) {
        keptColumns = next
        if next.zoom != canvas.zoom { fitCanvas() }
        if next != shownColumns { shownColumns = next }
    }

    func keep(window content: CGRect) {
        windowContent = content
    }

    func keep(panelCorner corner: CGPoint) {
        panelCorner = corner
        guard paneMotion == nil else { return }
        let origin = CGPoint(x: corner.x - SpotTokens.halo * scale, y: corner.y - SpotTokens.halo * scale)
        if origin != panelOrigin { panelOrigin = origin }
    }

    func showList(_ isShown: Bool) {
        if isShown != isListShown { isListShown = isShown }
    }

    public func dropArea(in content: CGSize) -> CGRect {
        let inset = SpotTokens.hubSidebarInset
        let width = isListShown ? shownColumns.split(in: content.width).list : content.width - shownColumns.shownPane
        return CGRect(x: inset, y: SpotTokens.hubTop, width: max(width - 2 * inset, 0), height: max(content.height - SpotTokens.hubTop - inset, 0))
    }

    public var bounds: CGRect? {
        keptBounds.map(onPanel)
    }

    func row(at point: CGPoint) -> String? {
        row(atWindow: CGPoint(x: point.x + panelOrigin.x, y: point.y + panelOrigin.y))
    }

    func rect(ofRow id: String) -> CGRect? {
        frame(inWindowOf: id).map(onPanel)
    }

    func toolbarFoot(at click: CGPoint) -> CGRect {
        CGRect(x: click.x, y: -panelOrigin.y, width: 0, height: SpotTokens.hubToolbar)
    }

    private func onPanel(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -panelOrigin.x, dy: -panelOrigin.y)
    }
}
