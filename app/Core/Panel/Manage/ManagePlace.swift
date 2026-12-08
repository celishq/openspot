import Foundation

public enum ManagePlace: String, CaseIterable, Sendable {
    case installed, store, running, needsYou, updates

    public var title: String {
        switch self {
        case .running: "Running"
        case .needsYou: "Needs You"
        case .updates: "Updates"
        case .installed: "All"
        case .store: "Store"
        }
    }

    public var symbol: String {
        switch self {
        case .installed: "square.grid.2x2"
        case .store: "bag"
        case .running: "play.circle"
        case .needsYou: "exclamationmark.triangle"
        case .updates: "arrow.down.circle"
        }
    }

    public var isSmart: Bool {
        self == .running || self == .needsYou || self == .updates
    }

    public var isAlert: Bool {
        self == .needsYou || self == .updates
    }

    var firstGrouping: ManageGrouping {
        self == .store ? .none : .panel
    }

    var firstLayout: ManageLayout {
        self == .store ? .icon : .list
    }
}
