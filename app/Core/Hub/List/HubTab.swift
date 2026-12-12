import Foundation

public enum HubTab: String, CaseIterable, Sendable {
    case spots
    case store

    public var title: String {
        switch self {
        case .spots: "Spots"
        case .store: "Store"
        }
    }

    public var symbol: String {
        switch self {
        case .spots: "books.vertical"
        case .store: "bag"
        }
    }
}
