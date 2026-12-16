public enum PanelSelection: Equatable, Sendable {
    case card(Int)
    case requests
    case nothing

    public var card: Int? {
        if case .card(let index) = self { index } else { nil }
    }
}
