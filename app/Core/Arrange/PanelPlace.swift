import Foundation

public enum PanelPlace: Equatable, Sendable {
    case placed(off: [String])
    case tooLarge
    case unknown
}
