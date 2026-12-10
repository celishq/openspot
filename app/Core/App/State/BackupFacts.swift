import Foundation

public struct BackupFacts: Codable, Equatable, Sendable {
    static let current = 1

    public let format: Int
    public let made: Date
    public let version: String
    public let mac: String

    public init(made: Date, version: String, mac: String) {
        format = Self.current
        self.made = made
        self.version = version
        self.mac = mac
    }
}
