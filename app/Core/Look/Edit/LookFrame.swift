public enum LookFrame: Hashable, Sendable {
    case card(SpotSize)
    case sheet
    case menu

    public static let fitted = SpotSize.all.map(LookFrame.card) + [.sheet, .menu]

    public var name: String {
        switch self {
        case .card(let size): size.name
        case .sheet: "sheet"
        case .menu: "menu"
        }
    }

    public var title: String {
        switch self {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        case .menu: "Actions ⌘K"
        }
    }

    public var size: SpotSize? {
        if case .card(let size) = self { size } else { nil }
    }
}
