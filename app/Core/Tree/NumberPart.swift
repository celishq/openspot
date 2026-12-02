import Foundation

public struct NumberPart: Equatable, Sendable {
    public let title: String?
    public let text: String
    public let color: PartColor?
    public let from: Double
    public let share: Double
    public let strength: Double

    public var to: Double {
        from + share
    }
}
