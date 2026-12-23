import Foundation

extension SiteReach {
    private static let pictureKeys: Set<String> = [ItemKey.icon.rawValue, ItemKey.file.rawValue]

    func admits(_ value: String) -> String? {
        guard case .sites(let sites) = self, WebPictures.isWeb(value) else { return value }
        guard let host = URL(string: value)?.host(), allows(host) else { return nil }
        return WebPictures.limited(value, to: sites.sorted())
    }

    func admitted(_ fields: [TextBlock.Field]) -> [TextBlock.Field] {
        guard self != .anySite else { return fields }
        let isPicture = fields.first?.key == BlockKind.picture.word
        return fields.compactMap { field in
            guard Self.pictureKeys.contains(field.key) || isPicture && field.key == "value" else { return field }
            return admits(field.value).map { TextBlock.Field(key: field.key, value: $0) }
        }
    }

    func admitted(_ blocks: [TextBlock]) -> [TextBlock] {
        guard self != .anySite else { return blocks }
        return blocks.map { TextBlock(fields: admitted($0.fields), firstLine: $0.firstLine, children: admitted($0.children)) }
    }
}
