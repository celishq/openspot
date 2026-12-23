import Foundation

public enum StoreVerdict: String, Sendable {
    case approved
    case rejected

    public var title: String {
        switch self {
        case .approved: "Approved"
        case .rejected: "Rejected"
        }
    }

    public var actingTitle: String {
        switch self {
        case .approved: "Approving"
        case .rejected: "Rejecting"
        }
    }

    var reasonToSign: String {
        switch self {
        case .approved: "approve a release of the Store"
        case .rejected: "reject a release of the Store"
        }
    }
}
