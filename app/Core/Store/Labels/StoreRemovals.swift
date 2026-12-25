public struct StoreRemovals: Codable, Equatable, Sendable {
    public enum Right: Equatable, Sendable {
        case owner
        case admin
    }

    var own: Set<String> = []
    var isAdmin = false

    func right(toRemove spot: String) -> Right? {
        own.contains(spot) ? .owner : isAdmin ? .admin : nil
    }
}
