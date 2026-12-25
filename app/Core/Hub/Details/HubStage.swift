import Foundation

public enum HubStage: Equatable, Sendable {
    case card
    case onPanel
    case searchField(SpotPlace)
    case picture(URL)
}
