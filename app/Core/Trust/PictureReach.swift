import Foundation

public enum PictureReach: Equatable, Sendable {
    case anySite
    case sites([String])

    private static let keys: Set<String> = [ItemKey.icon.rawValue, ItemKey.file.rawValue]

    func admits(_ value: String) -> String? {
        guard case .sites(let sites) = self, WebPictures.isWeb(value) else { return value }
        guard let host = URL(string: value)?.host(), SiteProxy.allows(host, in: sites) else { return nil }
        return WebPictures.limited(value, to: sites)
    }

    func admitted(_ fields: [TextBlock.Field]) -> [TextBlock.Field] {
        guard self != .anySite else { return fields }
        let isPicture = fields.first?.key == BlockKind.picture.word
        return fields.compactMap { field in
            guard Self.keys.contains(field.key) || isPicture && field.key == "value" else { return field }
            return admits(field.value).map { TextBlock.Field(key: field.key, value: $0) }
        }
    }

    func admitted(_ blocks: [TextBlock]) -> [TextBlock] {
        guard self != .anySite else { return blocks }
        return blocks.map { TextBlock(fields: admitted($0.fields), firstLine: $0.firstLine, children: admitted($0.children)) }
    }
}
