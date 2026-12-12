import Foundation

public struct DefaultedList<Item: Hashable & Sendable>: Equatable, Sendable {
    public let defaults: [Item]
    public let added: [Item]
    public let all: [Item]

    public init(defaults: [Item], added: [Item], key: (Item) -> String) {
        var seen: Set<String> = []
        self.defaults = defaults.filter { seen.insert(key($0)).inserted }
        self.added = added.filter { seen.insert(key($0)).inserted }
        all = self.defaults + self.added
    }
}
