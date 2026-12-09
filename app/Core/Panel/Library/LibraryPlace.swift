import CoreGraphics
import Foundation

public struct LibraryPlace: Equatable, Sendable {
    public var content: CGRect
    public var corner: CGPoint
    public var scale: CGFloat = 1
    public var canvas = CGSize.zero
    public var view = CGRect.zero

    public init(content: CGRect = .zero, corner: CGPoint = .zero) {
        self.content = content
        self.corner = corner
    }

    public func origin(at scale: CGFloat) -> CGPoint {
        CGPoint(x: corner.x - SpotTokens.halo * scale, y: corner.y - SpotTokens.halo * scale)
    }

    public var pane: DockFrame {
        let frame = CGRect(origin: origin(at: scale), size: CGSize(width: SpotTokens.windowWidth * scale, height: SpotTokens.windowHeight * scale))
        let margin = SpotTokens.libraryMargin
        let canvasRect = CGRect(x: corner.x - margin, y: corner.y - margin, width: canvas.width, height: canvas.height)
        let shown = view.isEmpty || canvas == .zero ? frame : canvasRect.intersection(view)
        return DockFrame(frame: onScreen(frame), scale: scale, shown: onScreen(shown))
    }

    private func onScreen(_ rect: CGRect) -> CGRect {
        CGRect(x: content.minX + rect.minX, y: content.maxY - rect.maxY, width: rect.width, height: rect.height)
    }
}
