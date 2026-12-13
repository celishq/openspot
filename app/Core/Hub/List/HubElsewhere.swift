import Foundation

public struct HubElsewhere: Equatable, Sendable {
    public let tab: HubTab
    public let count: Int

    public var title: String {
        "\(count) \(count == 1 ? "Result" : "Results") in \(tab.place)"
    }
}
