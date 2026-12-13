import Foundation

public enum HubAttention: Equatable, Sendable {
    case permission
    case rejected
    case newVerdict

    public var title: String {
        switch self {
        case .permission: "Needs permission"
        case .rejected: "Rejected"
        case .newVerdict: "New verdict"
        }
    }
}
