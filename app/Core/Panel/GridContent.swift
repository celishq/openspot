import Foundation

public enum GridContent: Sendable {
    case cards
    case search
    case slash

    public var isFixed: Bool {
        self == .cards
    }
}
