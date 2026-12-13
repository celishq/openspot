import Foundation

public struct HubElsewhere: Equatable, Sendable {
    public let tab: HubTab
    public let count: Int

    public var title: String {
        let place = switch tab {
        case .settings: "Settings"
        case .spots: "Your Spots"
        case .store: "the Store"
        }
        return "\(count) \(count == 1 ? "Result" : "Results") in \(place)"
    }
}
