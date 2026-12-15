public enum MenuGroup: Int, Comparable, Sendable {
    case use, change, spots, away

    static let words: [String: MenuGroup] = ["use": .use, "away": .away]

    public static func < (lhs: MenuGroup, rhs: MenuGroup) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
