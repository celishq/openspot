import CoreGraphics
import Foundation

public struct LibraryCanvas: Equatable, Sendable {
    public var pane: CGSize
    public var panel: CGSize

    public init(pane: CGSize = .zero, panel: CGSize = SpotTokens.libraryPanelSize) {
        self.pane = pane
        self.panel = panel
    }

    public var fit: CGFloat {
        let margins = 2 * SpotTokens.libraryMargin
        guard pane.width > 0, pane.height > 0, panel.width > 0, panel.height > 0 else { return 1 }
        let room = min((pane.width - margins) / panel.width, (pane.height - margins) / panel.height)
        return min(1, max(SpotTokens.libraryCanvasFloor, room))
    }

    public var scale: CGFloat {
        fit
    }

    public var content: CGSize {
        CGSize(width: panel.width * scale + 2 * SpotTokens.libraryMargin, height: panel.height * scale + 2 * SpotTokens.libraryMargin)
    }
}
