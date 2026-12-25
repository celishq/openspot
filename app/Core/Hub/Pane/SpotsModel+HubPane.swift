import CoreGraphics
import Foundation

extension SpotsModel {
    public func keepColumns(list: CGFloat? = nil, pane: CGFloat? = nil) {
        if let list { hub.pane.keep(list: list) }
        if let pane { hub.pane.keep(pane: pane) }
    }

    func readColumns() {
        guard let data = files.defaults.data(forKey: Self.columnsKey), let columns = try? JSONDecoder().decode(HubColumns.self, from: data) else { return }
        hub.pane.take(columns)
    }

    public func togglePane() {
        showPane(!hub.pane.isShown)
    }

    public func showPane(_ isShown: Bool) {
        asOnePress {
            guard isHubOpen, isShown != hub.pane.isShown else { return }
            var motion = 0
            change(.move, {
                motion = hub.pane.show(isShown)
            }, completion: { [hub] in hub.pane.settle(motion) })
            if !isShown, tip != nil { tip = nil }
        }
    }

    public func showList(_ isShown: Bool) {
        asOnePress {
            guard isShown != hub.pane.isListShown else { return }
            change(.move) { hub.pane.showList(isShown) }
        }
    }

    func saveColumns() {
        guard let data = try? JSONEncoder().encode(hub.pane.keptColumns) else { return }
        files.defaults.set(data, forKey: Self.columnsKey)
    }

    private static let columnsKey = "hubColumns"

    public func keepHub(window content: CGRect) {
        hub.pane.keep(window: content)
    }

    public func keepHubPanel(corner: CGPoint) {
        hub.pane.keep(panelCorner: corner)
    }

    public func keepCanvas(pane: CGRect) {
        host.snap { hub.pane.keep(canvas: pane) }
    }
}
