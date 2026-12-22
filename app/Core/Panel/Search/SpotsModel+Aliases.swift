import Foundation

extension SpotsModel {
    var spotAliases: [String: String] {
        Dictionary(config.search.aliases.filter { $0.run == nil }.map { ($0.spot, $0.word) }, uniquingKeysWith: { first, _ in first })
    }

    var aliasStandings: [AliasStanding] {
        config.search.aliases.map { alias in
            let entry = entry(alias.spot)
            let icon = alias.run.flatMap { run in entry.flatMap { runsByID[$0.id]?.list.all.first { $0.run == run }?.picture?.text } } ?? entry?.spot.picture
            return AliasStanding(alias: alias, name: entry?.spot.name ?? alias.spot, icon: icon, isFound: isFound(alias))
        }
    }

    private func isFound(_ alias: SearchAlias) -> Bool {
        let source = alias.run == nil ? Self.spotNames.id : alias.spot
        guard let source = searchSources.first(where: { $0.id == source }), source.isOn, !source.hiddenRuns.contains(alias.run ?? alias.spot) else { return false }
        guard let run = alias.run else { return entry(alias.spot)?.isFound == true }
        guard showsItems(of: source) else { return false }
        let list = list(of: source)
        return list.all.isEmpty || list.search != .off && list.all.contains { $0.run == run }
    }

    func aliasTarget(of target: Target?) -> SearchAlias? {
        guard let target, target.chip == nil, target.files == nil else { return nil }
        let entry = target.entry
        guard let item = target.item else {
            return entry.isFound ? SearchAlias(word: "", spot: entry.id, title: entry.spot.name) : nil
        }
        let alias = SearchAlias(word: "", spot: entry.spot.id, run: item.run, title: item.title)
        guard item.isNewRow != true, let list = runsByID[entry.spot.id]?.list ?? searchSources.first(where: { $0.id == entry.spot.id }).map(list(of:)),
              list.all.contains(where: { $0.run == item.run }) else { return nil }
        return isFound(alias) ? alias : nil
    }

    func openAlias(of target: Target) {
        guard let page = runs.aliasSheet, let alias = aliasTarget(of: target) else { return }
        let fields = ["spot": alias.spot, "title": alias.title, "name": target.entry.spot.name].merging(alias.run.map { ["run": $0] } ?? [:]) { first, _ in first }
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
        guard let entry = entry(spot) ?? (spot == SettingsBook.searchSpot.id ? Entry(spot: SettingsBook.searchSpot, run: nil) : nil) else {
            throw SpotError.failed(1, "Openspot has no spot `\(spot)`. Run `openspot spot list` to see each one.")
        }
        let title = run.map { title(ofRow: $0, in: spot) } ?? entry.spot.name
        let alias = SearchAlias(word: word, spot: spot, run: run, title: title)
        guard isFound(alias) else {
            throw SpotError.failed(1, "The search doesn't show \(run.map { "the item `\($0)` of \(entry.spot.name)" } ?? entry.spot.name), so an alias cannot open it.")
        }
        let known = config.search.aliases
        let change = AliasChange(alias: alias, moved: known.first { $0.word == word && $0.entry != alias.entry }, replaced: known.first { $0.word != word && $0.entry == alias.entry })
        try keepAliases { $0.keep(alias) }
        return change
    }

    public func remove(alias text: String) throws -> SearchAlias {
        guard let alias = config.search.aliases.first(where: { $0.word == SearchAlias.word(text) }) else {
            throw SpotError.failed(1, "Openspot has no alias `\(text)`. Run `openspot alias list` to see each one.")
        }
        try keepAliases { $0.remove(alias) }
        return alias
    }

    private func keepAliases(_ work: (inout SearchChoices) -> Void) throws {
        let written = asOnePress {
            Result {
                try write(.search) { $0.change(search: work) }
                searchRowsChanged()
            }
        }
        try written.get()
    }
}
