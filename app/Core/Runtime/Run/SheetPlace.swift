import Foundation

public enum SheetPlace: Hashable, Sendable {
    case panel
    case float

    public var isDetached: Bool {
        self != .panel
    }
}
