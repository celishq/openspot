import Foundation

public enum ManagePlace: String, CaseIterable, Sendable {
    case openspot, needsYou, all, offPanel, running, updates, discover, account

    public var title: String {
        switch self {
        case .openspot: "Openspot"
        case .needsYou: "Needs you"
        case .all: "All"
        case .offPanel: "Off the panel"
        case .running: "Running"
        case .updates: "Updates"
        case .discover: "Discover"
        case .account: "Account"
        }
    }

    public var symbol: String {
        switch self {
        case .openspot: "circle.circle"
        case .needsYou: "exclamationmark"
        case .all: "square.grid.2x2"
        case .offPanel: "square.dashed"
        case .running: "circle.fill"
        case .updates: "arrow.clockwise"
        case .discover: "star"
        case .account: "person.crop.circle"
        }
    }

    public var isCounted: Bool {
        self == .all || self == .offPanel || self == .running
    }

    public var isAlert: Bool {
        self == .needsYou || self == .updates
    }

    public var isStore: Bool {
        self == .updates || self == .discover
    }

    public var hasLayouts: Bool {
        self != .openspot && self != .account
    }

    var firstLayout: ManageLayout {
        self == .discover ? .grid : .list
    }
}
