import Foundation

public struct LinkPage: Codable, Equatable, Sendable {
    public var url: String
    public var title: String?
    public var icon: Data?

    public init(url: String, title: String? = nil, icon: Data? = nil) {
        self.url = url
        self.title = title
        self.icon = icon
    }

    init?(block: TextBlock) {
        guard let url = block.value("url") else { return nil }
        self.init(url: url, title: block.value("title"))
    }

    func block(icon: URL?) -> TextBlock {
        let fields: [(String, String?)] = [("url", url), ("title", title), ("icon", icon?.path)]
        return TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } })
    }
}
