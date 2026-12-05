public struct StoreScene: Equatable, Sendable {
    public let place: String?
    public let spot: String?
    public let sample: String?
    public let isSheet: Bool
    public let isModal: Bool
    public let add: String?
    public let link: String?
    public let isLight: Bool

    public init(
        place: String? = nil, spot: String? = nil, sample: String? = nil, isSheet: Bool = false, isModal: Bool = false, add: String? = nil, link: String? = nil,
        isLight: Bool = false
    ) {
        self.place = place
        self.spot = spot
        self.sample = sample
        self.isSheet = isSheet
        self.isModal = isModal
        self.add = add
        self.link = link
        self.isLight = isLight
    }
}
