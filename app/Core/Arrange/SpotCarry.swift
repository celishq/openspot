import Foundation

public struct SpotCarry: Equatable {
    public let entry: SpotsModel.Entry
    public var size: SpotSize
    public var isLanding = false
    public var isOverShelf: Bool

    public init(entry: SpotsModel.Entry, size: SpotSize, isOverShelf: Bool = false) {
        self.entry = entry
        self.size = size
        self.isOverShelf = isOverShelf
    }
}
