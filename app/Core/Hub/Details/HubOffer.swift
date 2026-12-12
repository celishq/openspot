import Foundation

public enum HubOffer: Equatable, Sendable {
    case get
    case installing
    case openInSpots
    case update
    case allow(String)

    public var title: String {
        switch self {
        case .get: "Get"
        case .installing: "Getting"
        case .openInSpots: "Open in Spots"
        case .update: "Update"
        case .allow(let title): title
        }
    }
}
