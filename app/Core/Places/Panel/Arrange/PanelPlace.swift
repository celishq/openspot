import Foundation

public enum PanelPlace: Equatable, Sendable {
    case placed
    case full
    case unknown

    static let fullWords = "The panel is full."
}
