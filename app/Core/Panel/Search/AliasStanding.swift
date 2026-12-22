import Foundation

public struct AliasStanding: Equatable, Sendable {
    public let alias: SearchAlias
    public let name: String
    public let icon: String?
    public let isFound: Bool
}

extension AliasStanding: PrintedRecord {
    private enum CodingKeys: String, CodingKey {
        case item, title, spot, run, name, icon, found
    }

    public func encode(to encoder: any Encoder) throws {
        var fields = encoder.container(keyedBy: CodingKeys.self)
        try fields.encode(alias.word, forKey: .item)
        try fields.encode(alias.title, forKey: .title)
        try fields.encode(alias.spot, forKey: .spot)
        try fields.encodeIfPresent(alias.run, forKey: .run)
        try fields.encode(name, forKey: .name)
        try fields.encodeIfPresent(icon, forKey: .icon)
        try fields.encode(isFound, forKey: .found)
    }

    var blocks: [[(String, String?)]] {
        [[("item", alias.word), ("title", alias.title), ("spot", alias.spot), ("run", alias.run), ("name", name), ("icon", icon), ("found", String(isFound))]]
    }
}
