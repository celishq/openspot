import Foundation

public enum HubOffer: Equatable, Sendable {
    case get
    case needs(MacVersion)
    case openInSpots
    case update
    case allow(String)
    case approve
    case judged(StoreVerdict)
    case publish(Int?)

    public var isShownOnly: Bool {
        switch self {
        case .needs, .judged: true
        default: false
        }
    }

    public var title: String {
        switch self {
        case .get: "Get"
        case .needs(let macOS): "Needs macOS \(macOS)"
        case .openInSpots: "Open in Spots"
        case .update: "Update"
        case .allow(let title): title
        case .approve: "Approve"
        case .judged(let verdict): verdict.title
        case .publish(let version): version.map { "Publish Version \($0)" } ?? "Publish"
        }
    }
}
