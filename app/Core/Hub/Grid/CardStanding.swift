public enum CardStanding: Equatable, Sendable {
    case onPanel
    case offPanel
    case noCard
    case off

    public var title: String? {
        switch self {
        case .offPanel: "Off panel"
        case .onPanel, .noCard, .off: nil
        }
    }
}
