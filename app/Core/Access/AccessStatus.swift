import Foundation

public enum AccessStatus: String, Sendable {
    case allowed, denied, unasked, unknown, unread

    public var word: String {
        switch self {
        case .allowed: "Allowed"
        case .denied: "Not allowed"
        case .unasked: "Not asked"
        case .unknown: "Unknown"
        case .unread: "Checking"
        }
    }

    public var sentence: String {
        switch self {
        case .allowed: "Openspot has this access."
        case .denied: "Openspot doesn’t have this access. Click Allow… to turn it on in System Settings."
        case .unasked: "Openspot hasn’t asked for this access yet."
        case .unknown: "Openspot can’t tell whether it has this access."
        case .unread: "Openspot is checking this access."
        }
    }
}
