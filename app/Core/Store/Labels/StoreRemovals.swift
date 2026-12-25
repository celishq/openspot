public struct StoreRemovals: Codable, Equatable, Sendable {
    public enum Right: Equatable, Sendable {
        case owner
        case admin
    }

    var own: Set<SpotListing> = []
    var isAdmin = false

    func right(toRemove listing: SpotListing) -> Right? {
        own.contains(listing) ? .owner : isAdmin ? .admin : nil
    }
}
