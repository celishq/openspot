public struct ListColumn: Equatable, Sendable {
    public let key: String
    public let title: String
    public let isNumber: Bool

    public func text(of item: SpotItem) -> String {
        item.fields.first { $0.key.hasPrefix(TextBlock.dataPrefix) && $0.key.dropFirst(TextBlock.dataPrefix.count) == key }?.value ?? ""
    }
}
