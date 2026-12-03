import Foundation

public enum ClipboardGiven: Equatable, Sendable {
    case input
    case file(String)
    case text(String)
}
