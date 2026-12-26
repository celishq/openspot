import Foundation

public struct LinkPage: Codable, Equatable, Sendable {
    public var title: String?
    public var icon: Data?
    public var site: String?
    public var description: String?

    public init(title: String? = nil, icon: Data? = nil, site: String? = nil, description: String? = nil) {
        self.title = title
        self.icon = icon
        self.site = site
        self.description = description
    }

    init(block: TextBlock) {
        self.init(title: block.value("title"), site: block.value("site"), description: block.value("description"))
    }

    func block(of url: URL, icon: String?) -> TextBlock {
        let fields: [(String, String?)] = [("url", url.absoluteString), ("title", title), ("site", site), ("description", description), ("icon", icon)]
        return TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } })
    }
}
