import Foundation

public struct FoundUpdate: Equatable, Sendable {
    public let version: String
    public let build: String

    public init(version: String, build: String) {
        self.version = version
        self.build = build
    }

    public init?(record: [String: String]?, newerThan current: String) {
        guard let version = record?["version"], let build = record?["build"], build.compare(current, options: .numeric) == .orderedDescending else { return nil }
        self.init(version: version, build: build)
    }

    public var record: [String: String] {
        ["version": version, "build": build]
    }
}
