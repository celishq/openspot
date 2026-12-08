import Foundation

public enum ManageLocation: String, CaseIterable, Sendable {
    case yours, openspot, store

    public var title: String {
        switch self {
        case .yours: "Your Spots"
        case .openspot: "Openspot"
        case .store: "Openspot Store"
        }
    }
}
