extension ListColumns {
    static func faults(in list: TextBlock) -> [String] {
        let name = list.fields.first?.value ?? ""
        let keys = Set(ListColumns(list: list)?.all.map(\.key) ?? [])
        let numbers = list.values(numbersKey).filter { !keys.contains($0) }.map { "the list \(name) has numbers=\($0), which names no column. Print column.\($0) with its title" }
        let pins = list.value(BlockKind.pinKey).flatMap { keys.contains($0) ? nil : ["the list \(name) has pin=\($0), which names no column. Print column.\($0) with its title"] } ?? []
        guard let sort = list.value(sortKey).map(ListSort.init), !sort.key.isEmpty, !keys.contains(sort.key) else { return numbers + pins }
        return numbers + pins + ["the list \(name) has sort=\(sort.text), which names no column. Print column.\(sort.key) with its title"]
    }
}
