import Foundation

public struct SearchSource: Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let spot: Spot
    public let isOn: Bool
    public let hidden: [HiddenRow]
}
