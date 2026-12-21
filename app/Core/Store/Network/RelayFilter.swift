import Foundation

public struct RelayFilter: Equatable, Sendable {
    public let ids: [String]?
    public let kinds: [Int]?
    public let tags: [String: [String]]

    public init(ids: [String]? = nil, kinds: [Int]? = nil, tags: [String: [String]] = [:]) {
        self.ids = ids
        self.kinds = kinds
        self.tags = tags
    }

    public func matches(_ event: NostrEvent) -> Bool {
        (ids?.contains(event.id) ?? true) && (kinds?.contains(event.kind) ?? true) && tags.allSatisfy { name, values in
            event.tags.contains { $0.count >= 2 && $0[0] == name && values.contains($0[1]) }
        }
    }

    public var json: String {
        let list = { (values: [String]) in "[" + values.joined(separator: ",") + "]" }
        var fields: [String] = []
        if let ids { fields.append("\"ids\":" + list(ids.map(NostrEvent.quoted))) }
        if let kinds { fields.append("\"kinds\":" + list(kinds.map(String.init))) }
        fields += tags.sorted { $0.key < $1.key }.map { NostrEvent.quoted("#" + $0.key) + ":" + list($0.value.map(NostrEvent.quoted)) }
        return "{" + fields.joined(separator: ",") + "}"
    }
}
