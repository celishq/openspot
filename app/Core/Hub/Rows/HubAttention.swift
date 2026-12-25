import Foundation

public enum HubAttention: Equatable, Sendable {
    case permission
    case rejected
    case removed

    public var title: String {
        switch self {
        case .permission: "Needs permission"
        case .rejected: "Rejected"
        case .removed: "Removed from the Store"
        }
    }
}
