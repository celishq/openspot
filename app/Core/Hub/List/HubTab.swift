import Foundation

public enum HubTab: String, CaseIterable, Sendable {
    case settings
    case spots
    case store

    public var title: String {
        switch self {
        case .settings: "Settings"
        case .spots: "Spots"
        case .store: "Store"
        }
    }

    public var place: String {
        switch self {
        case .settings: "Settings"
        case .spots: "Your Spots"
        case .store: "the Store"
        }
    }

    public var symbol: String {
        switch self {
        case .settings: "gearshape"
        case .spots: "square.grid.2x2"
        case .store: "bag"
        }
    }
}
