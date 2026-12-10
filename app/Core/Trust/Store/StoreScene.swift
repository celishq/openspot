public struct StoreScene: Equatable, Sendable {
    public let place: String?
    public let spot: String
    public let sample: String?
    public let isLight: Bool

    public init(
        spot: String, place: String? = nil, sample: String? = nil, isLight: Bool = false
    ) {
        self.place = place
        self.spot = spot
        self.sample = sample
        self.isLight = isLight
    }
}
