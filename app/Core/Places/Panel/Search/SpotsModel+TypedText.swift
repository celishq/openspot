import Foundation

extension SpotsModel {
    func typedAlias(_ text: String) -> Entry? {
        guard let line = TypedLine(text), let row = config.search.alias(named: runs.search(of: line.first))?.row,
              let entry = found(row), let item = entry.item, item.takesText else { return nil }
        return typed(item, of: entry.spot, line.rest)
    }

    func typedNames(_ text: String) -> [Entry] {
        guard let line = TypedLine(text) else { return [] }
        return searchPane.sources.filter(\.isOn).flatMap { source in
            let list = list(of: source)
            guard list.search != .off else { return [Entry]() }
            return list.askingItems.compactMap { asking in
                guard !source.hiddenRuns.contains(asking.item.run) else { return nil }
                return line.text(after: asking.name).map { typed(asking.item, of: source.spot, $0) }
            }
        }
    }

    private func typed(_ item: SpotItem, of spot: Spot, _ text: String) -> Entry {
        Entry(spot: spot, item: item.typing(text), detail: "With \"\(text)\"")
    }

    func launch(_ item: SpotItem, of entry: Entry) {
        use(entry.spot.id)
        searchPane.missed.drop()
        noteRun()
        remember(item, of: entry)
        let press = CommandAction(id: ScriptEntry.press.name, title: item.title, after: .close, wait: item.wait)
        ask(press, on: Target(entry: entry, item: item)) { [runsByID] in
            await runsByID[entry.id]?.answer(toPick: item)
        }
    }
}
