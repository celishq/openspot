import Foundation

public enum ManagePlace: String, CaseIterable, Sendable {
    case installed, running, needsYou, updates, store

    public var title: String {
        switch self {
        case .running: "Running"
        case .needsYou: "Needs You"
        case .updates: "Updates"
        case .installed: "All"
        case .store: "Store"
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
