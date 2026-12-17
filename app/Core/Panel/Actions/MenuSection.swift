public enum MenuSection: Equatable, Sendable {
    case use, change, spot(String), away

    static let words: [String: MenuSection] = ["use": .use, "away": .away]

    var order: Int {
        switch self {
        case .use: 0
        case .change: 1
        case .spot: 2
        case .away: 3
        }
    }

    var spot: String? {
        if case .spot(let name) = self { name } else { nil }
    }
}
