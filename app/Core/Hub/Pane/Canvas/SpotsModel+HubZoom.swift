import Foundation

extension SpotsModel {
    public func zoomCanvas(_ zoom: HubZoom) {
        asOnePress {
            guard isHubOpen, hub.pane.isShown, zoom != hub.pane.keptColumns.zoom else { return }
            hub.pane.zoom(zoom)
            saveColumns()
        }
    }

    public func zoomCanvas(closer: Bool) {
        guard let zoom = HubZoom.step(from: hub.pane.scale, closer: closer) else { return }
        zoomCanvas(zoom)
    }

    func takeZoomKey(_ key: ActionKey) -> Bool {
        guard isHubOpen, hub.pane.isShown, key.isCommand else { return false }
        switch key.name {
        case "=", "+": zoomCanvas(closer: true)
        case "-": zoomCanvas(closer: false)
        case "0": zoomCanvas(.fit)
        default: return false
        }
        return true
    }
}
