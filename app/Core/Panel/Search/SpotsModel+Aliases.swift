import Foundation

extension SpotsModel {
    var aliasStandings: [AliasStanding] {
        config.search.aliases.map { alias in
            let entry = entry(alias.row.spot)
            let icon = alias.row.run == nil ? nil : found(alias.row)?.item?.picture?.text
            return AliasStanding(alias: alias, name: entry?.spot.name ?? alias.row.spot, icon: icon ?? entry?.spot.picture, isFound: canOpen(alias.row))
        }
    }

    private func canOpen(_ row: SearchRow) -> Bool {
        found(row) != nil || isUnread(row)
    }

    private func isUnread(_ row: SearchRow) -> Bool {
        guard row.run != nil, let source = searchSources.first(where: { $0.id == row.source }), source.isOn, !source.hiddenRuns.contains(row.item) else { return false }
        return showsItems(of: source) && list(of: source).all.isEmpty
    }

    func aliasRow(of target: Target?) -> SearchRow? {
        guard let target, target.chip == nil, target.files == nil, target.item?.isNewRow != true else { return nil }
        let spot = target.entry.spot
        let row = SearchRow(spot: spot.id, run: target.item?.run, title: target.item?.title ?? spot.name)
        return found(row).map { _ in row }
    }

    func openAlias(of target: Target) {
        guard let page = runs.sheet(for: .alias), let row = aliasRow(of: target) else { return }
        let fields = ["spot": row.spot, "title": row.title, "name": target.entry.spot.name].merging(row.run.map { ["run": $0] } ?? [:]) { first, _ in first }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(fields),
              let words = String(decoding: data, as: UTF8.self).addingPercentEncoding(withAllowedCharacters: .alphanumerics) else { return }
        present(FlowSheet(spot: page, route: "set:" + words, title: "Set Alias"))
    }

    public func add(alias text: String, to spot: String, run: String?) throws -> AliasChange {
        guard let word = SearchAlias.word(text) else {
            throw SpotError.failed(1, "Openspot cannot use `\(text)`. An alias is one word that starts with a letter and holds letters, digits, `-`, `_` or `.`.")
        }
        guard let name = entry(spot)?.spot.name ?? (spot == SettingsBook.searchSpot.id ? SettingsBook.searchSpot.name : nil) else {
            throw SpotError.failed(1, "Openspot has no spot `\(spot)`. Run `openspot spot list` to see each one.")
        }
        let row = SearchRow(spot: spot, run: run, title: run ?? name)
        guard canOpen(row) else {
            throw SpotError.failed(1, "The search doesn't show \(run.map { "the item `\($0)` of \(name)" } ?? name), so an alias cannot open it.")
        }
        let alias = SearchAlias(word: word, row: run == nil ? row : row.titled(title(of: row)))
        let known = config.search.aliases
        let change = AliasChange(alias: alias, moved: known.first { $0.word == word && $0.row.id != row.id }, replaced: known.first { $0.word != word && $0.row.id == row.id })
        try saveSearch { try write(.search) { $0.change { $0.keep(alias) } } }
        return change
    }

    public func remove(alias text: String) throws -> SearchAlias {
        guard let alias = config.search.aliases.first(where: { $0.word == SearchAlias.word(text) }) else {
            throw SpotError.failed(1, "Openspot has no alias `\(text)`. Run `openspot alias list` to see each one.")
        }
        try saveSearch { try write(.search) { $0.change { $0.remove(alias) } } }
        return alias
    }
}
