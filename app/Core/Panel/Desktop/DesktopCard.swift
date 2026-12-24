public struct DesktopCard: Equatable, Sendable {
    public let id: String
    public let size: SpotSize

    public init(id: String, size: SpotSize) {
        self.id = id
        self.size = size
    }
}
