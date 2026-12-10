import CoreGraphics
import Foundation

public struct DockFrame: Equatable, Sendable {
    public var frame: CGRect
    public var scale: CGFloat
    public var shown: CGRect

    public init(frame: CGRect, scale: CGFloat = 1, shown: CGRect? = nil) {
        self.frame = frame
        self.scale = scale
        self.shown = shown ?? frame
    }
}
