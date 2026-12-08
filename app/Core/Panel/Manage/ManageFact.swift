import Foundation

public struct ManageFact: Identifiable, Equatable, Sendable {
    public let name: String
    public let value: String

    public var id: String {
        name
    }
}
