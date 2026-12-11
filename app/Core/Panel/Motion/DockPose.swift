import CoreGraphics
import Foundation

public struct DockPose: Equatable, Sendable {
    public var offset: CGSize
    public var scale: CGFloat

    public init(offset: CGSize, scale: CGFloat) {
        self.offset = offset
        self.scale = scale
    }
}
