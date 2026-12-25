import Foundation

public enum ClipboardGiven: Equatable, Sendable {
    case input
    case files([String])
    case text(String)
}
