import Foundation

public enum PanelContent: Sendable {
    case cards
    case search
    case slash

    public var isFixed: Bool {
        self == .cards
    }
}
