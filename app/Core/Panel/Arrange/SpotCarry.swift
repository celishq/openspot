import Foundation

public struct SpotCarry: Equatable {
    public let entry: SpotsModel.Entry
    public var size: SpotSize
    public var face: ViewTree?
    public var isOverPanel = true
    public var scale: CGFloat = 1
    public var grab = CGPoint.zero

    public init(entry: SpotsModel.Entry, size: SpotSize, face: ViewTree? = nil) {
        self.entry = entry
        self.size = size
        self.face = face
    }
}
