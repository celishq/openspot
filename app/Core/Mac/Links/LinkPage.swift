import Foundation

public struct LinkPage: Codable, Equatable, Sendable {
    public var title: String?
    public var icon: Data?

    public init(title: String? = nil, icon: Data? = nil) {
        self.title = title
        self.icon = icon
    }

    init(block: TextBlock) {
        self.init(title: block.value("title"))
    }

    func block(of url: URL, icon: String?) -> TextBlock {
        let fields: [(String, String?)] = [("url", url.absoluteString), ("title", title), ("icon", icon)]
        return TextBlock(fields: fields.compactMap { key, value in value.map { TextBlock.Field(key: key, value: $0) } })
    }
}
