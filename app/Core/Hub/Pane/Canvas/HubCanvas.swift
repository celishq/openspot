import CoreGraphics
import Foundation

public struct HubCanvas: Equatable, Sendable {
    public var pane: CGSize
    public var panel: CGSize
    public var zoom: HubZoom

    public init(pane: CGSize = .zero, panel: CGSize = SpotTokens.hubPanelSize, zoom: HubZoom = .fit) {
        self.pane = pane
        self.panel = panel
        self.zoom = zoom
    }

    public var fit: CGFloat {
        let margins = 2 * SpotTokens.hubMargin
        let edges = SpotTokens.hubCanvasEdges
        guard pane.width > 0, pane.height > 0, panel.width > 0, panel.height > 0 else { return 1 }
        let room = min((pane.width - margins) / panel.width, (pane.height - edges) / panel.height)
        return min(1, room)
    }

    public var scale: CGFloat {
        zoom.scale ?? fit
    }

    public var content: CGSize {
        CGSize(width: panel.width * scale + 2 * SpotTokens.hubMargin, height: panel.height * scale + SpotTokens.hubCanvasEdges)
    }

    public var scrollsAcross: Bool {
        content.width > pane.width + 0.5
    }

    public var scrollsDown: Bool {
        content.height > pane.height + 0.5
    }
}
