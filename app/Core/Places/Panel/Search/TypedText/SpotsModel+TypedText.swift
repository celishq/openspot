import Foundation

extension SpotsModel {
    func typedRows(_ text: String) -> (lead: Entry?, named: [Entry]) {
        guard let line = TypedLine(text) else { return (nil, []) }
        let alias = config.search.alias(named: runs.search(of: line.first))?.row
        let lead = alias.flatMap(found).flatMap { entry in
            entry.item.flatMap { $0.takesText ? typed($0, of: entry.spot, line.rest) : nil }
        }
        let named = searchPane.sources.filter(\.isOn).flatMap { source in
            let list = list(of: source)
            guard list.search != .off else { return [Entry]() }
            return list.takingItems.compactMap { taking in
                guard !source.hiddenRuns.contains(taking.item.run) else { return nil }
                return line.text(after: taking.name).map { typed(taking.item, of: source.spot, $0) }
            }
        }
        return (lead, named)
    }

    private func typed(_ item: SpotItem, of spot: Spot, _ text: String) -> Entry {
        Entry(spot: spot, item: item.typing(text), detail: "With \"\(text)\"")
    }

    static func merged(_ found: [Entry], with typed: [Entry], room: Int) -> [Entry] {
        let texts = Dictionary(typed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let ids = Set(found.map(\.id))
        return found.map { texts[$0.id] ?? $0 } + typed.filter { !ids.contains($0.id) }.prefix(max(room, 0))
    }
}
