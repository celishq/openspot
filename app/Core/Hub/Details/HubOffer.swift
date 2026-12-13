import Foundation

public enum HubOffer: Equatable, Sendable {
    case get
    case openInSpots
    case update
    case allow(String)
    case approve
    case publish(Int?)

    public var title: String {
        switch self {
        case .get: "Get"
        case .openInSpots: "Open in Spots"
        case .update: "Update"
        case .allow(let title): title
        case .approve: "Approve"
        case .publish(let version): version.map { "Publish Version \($0)" } ?? "Publish"
        }
    }

    public var runningTitle: String {
        switch self {
        case .get: "Getting"
        case .approve: "Approving"
        case .publish: "Publishing"
        case .openInSpots, .update, .allow: title
        }
    }
}
