import Foundation

public enum PanelTop: Equatable, Sendable {
    case placed(off: [String])
    case tooLarge
    case unknown
}
