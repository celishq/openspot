import Foundation

public enum ReleaseStatus: Codable, Hashable, Sendable {
    case waiting
    case approved
    case rejected(reason: String)

    var word: String {
        switch self {
        case .waiting: "waiting"
        case .approved: "approved"
        case .rejected: "rejected"
        }
    }

    var reason: String? {
        if case .rejected(let reason) = self { reason } else { nil }
    }
}
