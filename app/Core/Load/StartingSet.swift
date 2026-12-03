import Foundation

public struct StartingSet: Equatable, Sendable {
    static let ids: Set<String> = ["apps", "caffeinate", "color-picker", "emoji", "files", "links", "settings", "snippets", "translate"]

    public let core: [String]
    public let store: [String]

    public init(core: [String], store: [String]) {
        self.core = core
        self.store = store
    }

    public var all: [String] {
        core + store
    }
}
