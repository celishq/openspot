import Foundation

public enum SpotReadiness: String, CaseIterable, Sendable {
    case ready, access, review, unread

    public static let explained: [SpotReadiness] = [.ready, .access]

    public var lacks: Bool {
        self == .access || self == .review
    }

    public var word: String {
        switch self {
        case .access, .review: "Needs permission"
        case .ready: "Ready"
        case .unread: "Checking"
        }
    }

    public var line: String {
        switch self {
        case .ready: "Has every permission it needs."
        case .access: "Waits for you to give a permission."
        case .review: "Tried to use a permission it didn’t list. You can allow it."
        case .unread: "Checking what it needs."
        }
    }

    public var fix: String? {
        lacks ? "Allow…" : nil
    }
}
