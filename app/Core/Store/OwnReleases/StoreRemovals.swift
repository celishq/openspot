public struct StoreRemovals: Codable, Equatable, Sendable {
    public enum Reach: Equatable, Sendable {
        case own
        case admin
    }

    var own: Set<String> = []
    var isAdmin = false

    func reach(of spot: String) -> Reach? {
        own.contains(spot) ? .own : isAdmin ? .admin : nil
    }
}
