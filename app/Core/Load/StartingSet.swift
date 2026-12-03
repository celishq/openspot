import Foundation

public struct StartingSet: Equatable, Sendable {
    static let ids = ["start", "apps", "files", "links", "system", "emoji", "snippets", "settings", "calculator"]

    public let core: [String]
    public let store: [String]

    public init(core: [String], store: [String]) {
        self.core = core
        self.store = store
    }

    public var all: [String] {
        let chosen = Set(core + store)
        return Self.ids.filter(chosen.contains)
    }
}
