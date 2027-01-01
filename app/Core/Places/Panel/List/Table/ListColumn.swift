public struct ListColumn: Equatable, Sendable {
    public let key: String
    public let title: String
    public let isNumber: Bool

    public func text(of item: SpotItem) -> String {
        item.fields.first(where: holds)?.value ?? ""
    }

    public func lines(of item: SpotItem) -> [String] {
        item.fields.filter(holds).map(\.value)
    }

    private func holds(_ field: TextBlock.Field) -> Bool {
        field.key.hasPrefix(TextBlock.dataPrefix) && field.key.dropFirst(TextBlock.dataPrefix.count) == key
    }
}
