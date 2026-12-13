import Foundation

public struct MacDisplay: Equatable, Sendable {
    public let id: UInt32
    public let name: String
    public let isAsleep: Bool

    public init(id: UInt32, name: String, isAsleep: Bool = false) {
        self.id = id
        self.name = name
        self.isAsleep = isAsleep
    }
}
