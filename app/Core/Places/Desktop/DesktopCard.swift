public struct DesktopCard: Equatable, Sendable {
    public let id: String
    public let size: SpotSize
    public let place: DesktopPlace?
    public let isInFront: Bool

    public init(id: String, size: SpotSize, place: DesktopPlace? = nil, isInFront: Bool = false) {
        self.id = id
        self.size = size
        self.place = place
        self.isInFront = isInFront
    }
}
