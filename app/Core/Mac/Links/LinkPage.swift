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

    var about: [(key: String, value: String)] {
        [("site", site), ("description", description)].compactMap { key, value in value.map { (key, $0) } }
    }

    func block(of url: URL, icon: String?) -> TextBlock {
        let fields = [("url", url.absoluteString)] + (title.map { [("title", $0)] } ?? []) + about + (icon.map { [("icon", $0)] } ?? [])
        return TextBlock(fields: fields.map { TextBlock.Field(key: $0, value: $1) })
    }
}
