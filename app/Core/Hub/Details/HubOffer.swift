import Foundation

public enum HubOffer: Equatable, Sendable {
    case get
    case installing
    case openInSpots
    case update
    case allow(String)
    case approve
    case approving
    case publish(Int?)
    case publishing

    public var isBusy: Bool {
        self == .installing || self == .approving || self == .publishing
    }

    public var title: String {
        switch self {
        case .get: "Get"
        case .installing: "Getting"
        case .openInSpots: "Open in Spots"
        case .update: "Update"
        case .allow(let title): title
        case .approve: "Approve"
        case .approving: "Approving"
        case .publish(let version): version.map { "Publish Version \($0)" } ?? "Publish"
        case .publishing: "Publishing"
        }
    }
}
