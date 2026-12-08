import Foundation

public enum ManagePlace: String, CaseIterable, Sendable {
    case running, needsYou, updates, installed, store

    public var title: String {
        switch self {
        case .running: "Running"
        case .needsYou: "Needs You"
        case .updates: "Updates"
        case .installed: "Installed"
        case .store: "Openspot Store"
        }
    }

    public var symbol: String {
        switch self {
        case .running: "circle.fill"
        case .needsYou: "exclamationmark"
        case .updates: "arrow.clockwise"
        case .installed: "square.grid.2x2"
        case .store: "bag"
        }
    }

    public var isSmart: Bool {
        self == .running || self == .needsYou || self == .updates
    }

    public var isAlert: Bool {
        self == .needsYou || self == .updates
    }

    var firstLayout: ManageLayout {
        self == .store ? .icon : .list
    }
}
