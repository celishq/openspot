import CoreGraphics
import Foundation

public struct LibraryCanvas: Equatable, Sendable {
    public var pane: CGSize
    public var panel: CGSize
    public var zoom: LibraryZoom

    public init(pane: CGSize = .zero, panel: CGSize = SpotTokens.libraryPanelSize, zoom: LibraryZoom = .fit) {
        self.pane = pane
        self.panel = panel
        self.zoom = zoom
    }

    public var fit: CGFloat {
        let margins = 2 * SpotTokens.libraryMargin
        let edges = SpotTokens.libraryTop + SpotTokens.libraryMargin
        guard pane.width > 0, pane.height > 0, panel.width > 0, panel.height > 0 else { return 1 }
        let room = min((pane.width - margins) / panel.width, (pane.height - edges) / panel.height)
        return min(1, room)
    }

    public var scale: CGFloat {
        zoom.scale ?? fit
    }

    public var content: CGSize {
        CGSize(width: panel.width * scale + 2 * SpotTokens.libraryMargin, height: panel.height * scale + SpotTokens.libraryTop + SpotTokens.libraryMargin)
    }

    public var scrollsAcross: Bool {
        content.width > pane.width + 0.5
    }

    public var scrollsDown: Bool {
        content.height > pane.height + 0.5
    }
}
