public struct StoreScene: Equatable, Sendable {
    public let place: String?
    public let spot: String?
    public let sample: String?
    public let isSheet: Bool
    public let isModal: Bool
    public let isLight: Bool

    public init(
        place: String? = nil, spot: String? = nil, sample: String? = nil, isSheet: Bool = false, isModal: Bool = false, isLight: Bool = false
    ) {
        self.place = place
        self.spot = spot
        self.sample = sample
        self.isSheet = isSheet
        self.isModal = isModal
        self.isLight = isLight
    }
}
