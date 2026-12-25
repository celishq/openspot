import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class HubPane {
    @ObservationIgnored private var keptBounds: CGRect?
    public private(set) var panelOrigin = CGPoint.zero
    @ObservationIgnored private var windowContent = CGRect.zero
    @ObservationIgnored private var panelCorner = CGPoint.zero
    @ObservationIgnored private var frame = CGRect.zero
    @ObservationIgnored public private(set) var keptColumns = HubColumns()
    @ObservationIgnored private var motion: Int?
    @ObservationIgnored private var motions = 0
    public private(set) var shownColumns = HubColumns()
    public private(set) var isListShown = true
    public private(set) var canvas = HubCanvas()

    public var scale: CGFloat {
        canvas.scale
    }

    public var isShown: Bool {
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
        motion = nil
        lay(next)
    }

    func keep(list width: CGFloat) {
        guard motion == nil, width > 0 else { return }
        keptColumns.list = width
    }

    func keep(pane width: CGFloat) {
        guard motion == nil, isShown, width > 0 else { return }
        keptColumns.pane = width
    }

    func keep(canvas pane: CGRect) {
        guard motion == nil, isShown, pane.width > 0, pane.height > 0 else { return }
        frame = pane
        lay(HubCanvas(pane: pane.size, panel: canvas.panel, zoom: keptColumns.zoom))
    }

    func fitCanvas() {
        lay(HubCanvas(pane: canvas.pane, panel: canvas.panel, zoom: keptColumns.zoom))
    }

    func take(panel size: CGSize) {
        lay(HubCanvas(pane: canvas.pane, panel: size, zoom: keptColumns.zoom))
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

    func holds(_ point: CGPoint) -> Bool {
        frame.isEmpty || frame.contains(CGPoint(x: panelOrigin.x + point.x * scale, y: panelOrigin.y + point.y * scale))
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

    func show(_ isShown: Bool) -> Int {
        motions += 1
        motion = motions
        var next = keptColumns
        next.isPaneShown = isShown
        lay(next)
        return motions
    }

    func settle(_ motion: Int? = nil) {
        guard motion == nil || motion == self.motion else { return }
        self.motion = nil
        keep(panelCorner: panelCorner)
    }

    private func lay(_ next: HubColumns) {
        keptColumns = next
        if next.zoom != canvas.zoom { fitCanvas() }
        if next != shownColumns { shownColumns = next }
    }

    public func keep(bounds rect: CGRect) {
        keptBounds = rect
    }

    func keep(window content: CGRect) {
        windowContent = content
    }

    func keep(panelCorner corner: CGPoint) {
        panelCorner = corner
        guard motion == nil else { return }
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

    func toolbarFoot(at click: CGPoint) -> CGRect {
        CGRect(x: click.x, y: -panelOrigin.y, width: 0, height: SpotTokens.hubToolbar)
    }

    func onPanel(_ rect: CGRect) -> CGRect {
        rect.offsetBy(dx: -panelOrigin.x, dy: -panelOrigin.y)
    }
}
