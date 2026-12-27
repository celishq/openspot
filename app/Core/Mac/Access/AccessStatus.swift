import Foundation

public enum AccessStatus: String, Sendable {
    case allowed, denied, unasked, unknown, unread

    static let unaskedText = "status=\(unasked.rawValue)\n"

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
        case .allowed: "Openspot has this permission."
        case .denied: "Openspot doesn’t have this permission. Click Allow… to turn it on in System Settings."
        case .unasked: "Openspot hasn’t asked for this permission yet."
        case .unknown: "Openspot can’t tell whether it has this permission."
        case .unread: "Openspot is checking this permission."
        }
    }
}
