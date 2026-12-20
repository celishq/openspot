import Foundation

extension SpotsModel {
    public func keepHub(window content: CGRect) {
        hub.keep(window: content)
    }

    public func keepHubPanel(corner: CGPoint) {
        hub.keep(panelCorner: corner)
    }

    public func keepCanvas(pane: CGRect) {
        host.snap { hub.keep(canvas: pane) }
    }

    func fillHub() {
        asOnePress {
            guard isHubOpen, !hub.isFilled else { return }
            snap { hub.isFilled = true }
        }
    }
}
