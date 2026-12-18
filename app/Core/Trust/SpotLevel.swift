import Foundation

public enum SpotLevel: String, CaseIterable, Sendable {
    case keepsToItself = "keeps-to-itself"
    case reads
    case sends
    case readsAndSends = "reads-and-sends"
    case fullAccess = "full-access"

    public var title: String {
        switch self {
        case .keepsToItself: "Keeps to itself"
        case .reads: "Reads"
        case .sends: "Sends"
        case .readsAndSends: "Reads and sends"
        case .fullAccess: "Full access"
        }
    }

    public var symbol: String {
        switch self {
        case .keepsToItself: "lock.shield"
        case .reads: "eye"
        case .sends: "paperplane"
        case .readsAndSends: "exclamationmark.triangle"
        case .fullAccess: "exclamationmark.shield.fill"
        }
    }

    public var isMarked: Bool {
        self != .keepsToItself
    }
}
