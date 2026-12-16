public struct SpotArrival: Identifiable, Equatable {
    public let card: SpotCarry
    public let placement: SpotPlacement

    public var id: String {
        card.entry.id
    }
}
