import Foundation

public struct StartingSet: Equatable, Sendable {
    static let ids = ["alerts", "start", "apps", "files", "links", "emoji", "snippets", "settings"]

    public let core: [String]

    public init(core: [String]) {
        self.core = core
    }

    public var all: [String] {
        let chosen = Set(core)
        return Self.ids.filter(chosen.contains)
    }
}
