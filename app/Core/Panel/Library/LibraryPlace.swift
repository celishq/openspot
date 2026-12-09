import CoreGraphics
import Foundation

public struct LibraryPlace: Equatable, Sendable {
    public var content: CGRect
    public var corner: CGPoint

    public init(content: CGRect = .zero, corner: CGPoint = .zero) {
        self.content = content
        self.corner = corner
    }

    public func origin(at scale: CGFloat) -> CGPoint {
        CGPoint(x: corner.x - SpotTokens.halo * scale, y: corner.y - SpotTokens.halo * scale)
    }

    public var pane: CGRect {
        let origin = origin(at: 1)
        return CGRect(x: content.minX + origin.x, y: content.maxY - origin.y - SpotTokens.windowHeight, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
    }
}
