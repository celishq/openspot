import Foundation

public struct HubElsewhere: Equatable, Sendable {
    public let tab: HubTab
    public let count: Int

    public var title: String {
        let place = tab == .store ? "the Store" : "Your Library"
        return "\(count) \(count == 1 ? "Result" : "Results") in \(place)"
    }
}
