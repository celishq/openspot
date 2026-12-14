import Foundation

public enum ReleaseStatus: Codable, Hashable, Sendable {
    case waiting
    case approved
    case rejected(reason: String)
    case removed(reason: String)

    var word: String {
        switch self {
        case .waiting: "waiting"
        case .approved: "approved"
        case .rejected: "rejected"
        case .removed: "removed"
        }
    }

    var reason: String? {
        switch self {
        case .rejected(let reason): reason
        case .removed(let reason): reason.isEmpty ? nil : reason
        default: nil
        }
    }
}
