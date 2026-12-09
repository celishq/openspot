import CoreGraphics
import Foundation

public struct LibraryPlace: Equatable, Sendable {
    public var content: CGRect
    public var origin: CGPoint

    public init(content: CGRect = .zero, origin: CGPoint = .zero) {
        self.content = content
        self.origin = origin
    }

    public var pane: CGRect {
        CGRect(x: content.minX + origin.x, y: content.maxY - origin.y - SpotTokens.windowHeight, width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
    }
}
