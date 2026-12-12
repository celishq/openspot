import Foundation

public enum ReleaseStanding: Equatable, Sendable {
    case waiting
    case approved
    case rejected(String)

    public var title: String {
        switch self {
        case .waiting: "Waiting for review"
        case .approved: "Approved"
        case .rejected: "Rejected"
        }
    }

    public var reason: String? {
        if case .rejected(let reason) = self { reason } else { nil }
    }
}
