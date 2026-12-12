import CoreGraphics
import Foundation

public struct LibraryPlace: Equatable, Sendable {
    public var content: CGRect
    public var corner: CGPoint
    public var view = CGRect.zero

    public init(content: CGRect = .zero, corner: CGPoint = .zero) {
        self.content = content
        self.corner = corner
    }

    public var width: CGFloat {
        content.isEmpty ? SpotTokens.libraryWindowSize.width : content.width
    }

    public func origin(at scale: CGFloat) -> CGPoint {
        CGPoint(x: corner.x - SpotTokens.halo * scale, y: corner.y - SpotTokens.halo * scale)
    }

    public func dock(on canvas: LibraryCanvas) -> DockFrame {
        let scale = canvas.scale
        let frame = CGRect(origin: origin(at: scale), size: CGSize(width: SpotTokens.windowWidth * scale, height: SpotTokens.windowHeight * scale))
        let margin = SpotTokens.libraryMargin
        let canvasRect = CGRect(x: corner.x - margin, y: corner.y - SpotTokens.libraryTop, width: canvas.content.width, height: canvas.content.height)
        let shown = view.isEmpty || canvas.content == .zero ? frame : canvasRect.intersection(view)
        return DockFrame(frame: onScreen(frame), scale: scale, shown: onScreen(shown))
    }

    private func onScreen(_ rect: CGRect) -> CGRect {
        CGRect(x: content.minX + rect.minX, y: content.maxY - rect.maxY, width: rect.width, height: rect.height)
    }
}
