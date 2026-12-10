import Foundation

public enum PanelMotion: Equatable, Sendable {
    case grow(isOpen: Bool)
    case dock(isOpen: Bool)
    case move
    case fade
}
