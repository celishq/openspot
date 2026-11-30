import CoreGraphics

public struct ShelfCard: Equatable {
    public let entry: SpotsModel.Entry
    public let size: SpotSize
    public let rect: CGRect
    public let sizes: [SpotSize]
}
