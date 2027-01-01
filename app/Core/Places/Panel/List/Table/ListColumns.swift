public struct ListColumns: Equatable, Sendable {
    static let prefix = "column."
    static let numbersKey = "numbers"
    static let sortKey = "sort"

    public let all: [ListColumn]
    public let pinned: ListColumn?
    public let sort: ListSort?

    init?(list: TextBlock) {
        let numbers = list.values(Self.numbersKey)
        let named: [ListColumn] = list.fields.compactMap { field in
            guard field.key.hasPrefix(Self.prefix), field.key.count > Self.prefix.count, !field.value.isEmpty else { return nil }
            let key = String(field.key.dropFirst(Self.prefix.count))
            return ListColumn(key: key, title: field.value, isNumber: numbers.contains(key))
        }
        let pin = list.value(BlockKind.pinKey)
        let last = named.first { $0.key == pin }
        pinned = last
        all = named.filter { $0 != last } + [last].compactMap(\.self)
        sort = list.fields.first { $0.key == Self.sortKey }.map { ListSort(text: $0.value) }
        if all.isEmpty { return nil }
    }

    public var amount: ListColumn? {
        all.first(where: \.isNumber)
    }

    func sorted(by key: String, after asked: ListSort? = nil) -> ListSort {
        let last = asked ?? sort
        let startsDown = all.contains { $0.key == key && $0.isNumber }
        return ListSort(key: key, isDown: last?.key == key ? last?.isDown == false : startsDown)
    }
}
