import Foundation

public struct SearchChoices: Equatable, Sendable {
    public private(set) var order: [String]?
    public private(set) var hidden: [HiddenRow] = []
    public private(set) var aliases: [SearchAlias] = []

    static let orderKey = "search-order"
    static let hiddenTable = "search-hidden"

    init() {}

    init(document: ConfigDocument, faults: inout [String], unread: inout [ConfigDocument.Table]) {
        switch document.values[Self.orderKey] {
        case .strings(let ids)?: order = ids
        case nil: break
        default: faults.append("config.toml: \(Self.orderKey) is a list of spot IDs, such as [\"links\", \"apps\"].")
        }
        for table in document.tables(named: Self.hiddenTable) {
            guard case .string(let spot)? = table["spot"], case .string(let run)? = table["run"] else {
                faults.append("config.toml: an item hidden from the search needs a spot and a run.")
                unread.append(table)
                continue
            }
            let title: String = if case .string(let title)? = table["title"] { title } else { run }
            hidden.append(HiddenRow(spot: spot, run: run, title: title))
        }
        for table in document.sections where table.name == SearchAlias.section {
            for key in table.keys {
                guard let alias = SearchAlias(key: key, value: table[key]), !aliases.contains(where: { $0.word == alias.word }) else {
                    faults.append("config.toml: the alias \(key) needs a word of its own and a spot, such as gh = { spot = \"links\" }.")
                    continue
                }
                aliases.append(alias)
            }
        }
    }

    var tables: [ConfigDocument.Table] {
        hidden.map { ConfigDocument.Table(Self.hiddenTable, [("spot", .string($0.spot)), ("run", .string($0.run)), ("title", .string($0.title))]) }
    }

    mutating func order(_ ids: [String]) {
        order = ids
    }

    mutating func hide(_ row: HiddenRow) {
        hidden.removeAll { $0 == row }
        hidden.append(row)
    }

    mutating func unhide(_ row: HiddenRow) {
        hidden.removeAll { $0 == row }
    }

    mutating func keep(_ alias: SearchAlias) {
        let place = aliases.firstIndex { $0.word == alias.word || $0.entry == alias.entry } ?? aliases.endIndex
        aliases.removeAll { $0.word == alias.word || $0.entry == alias.entry }
        aliases.insert(alias, at: min(place, aliases.endIndex))
    }

    mutating func remove(_ alias: SearchAlias) {
        aliases.removeAll { $0.word == alias.word }
    }

    func alias(of spot: String) -> SearchAlias? {
        aliases.first { $0.spot == spot && $0.run == nil }
    }

    func hidden(of spot: String) -> [HiddenRow] {
        hidden.filter { $0.spot == spot }
    }
}
