import CoreGraphics
import Foundation

public struct HubPlace: Equatable, Sendable {
    public var content: CGRect
    public var corner: CGPoint
    public var view = CGRect.zero

    public init(content: CGRect = .zero, corner: CGPoint = .zero) {
        self.content = content
        self.corner = corner
    }

    public var width: CGFloat {
        content.isEmpty ? SpotTokens.hubWindowSize.width : content.width
    }

    public func origin(at scale: CGFloat) -> CGPoint {
        CGPoint(x: corner.x - SpotTokens.halo * scale, y: corner.y - SpotTokens.halo * scale)
    }
}
