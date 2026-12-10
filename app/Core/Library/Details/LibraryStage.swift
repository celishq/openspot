import Foundation

public enum LibraryStage: Equatable, Sendable {
    case card
    case onPanel
    case searchField(SpotPlace)
}
