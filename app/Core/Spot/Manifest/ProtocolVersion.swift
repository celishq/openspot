import Foundation

public struct ProtocolVersion: Equatable, Sendable {
    public static let current = ProtocolVersion(major: 1, minor: 0)
    static let variable = "OPENSPOT_PROTOCOL"

    public let major: Int
    public let minor: Int

    public init(major: Int, minor: Int) {
        self.major = major
        self.minor = minor
    }

    public init?(text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }),
              let major = Int(parts[0]), let minor = parts.count == 2 ? Int(parts[1]) : 0 else { return nil }
        self.init(major: major, minor: minor)
    }

    public var text: String {
        "\(major).\(minor)"
    }
}
