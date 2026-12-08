import Foundation

public enum ManageStage: Equatable, Sendable {
    case card
    case onPanel
    case searchField(SpotPlace)
}
