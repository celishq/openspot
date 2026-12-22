import Foundation

extension SpotsModel {
    func commandEntries(_ command: SlashCommand) -> [Entry] {
        let query = runs.search(of: command.word)
        return commands.entries(matching: query, first: config.search.alias(named: query)?.row.id, text: command.text, limit: command.word.isEmpty ? .max : Self.searchLimit)
    }

    func launch(_ shown: Entry, with text: String) {
        guard let entry = entry(shown.spot.id) else { return }
        let button = commands.button(of: shown)
        if let button, case .word = button.kind { return call(button, of: entry, text) }
        if text.isEmpty {
            if let button { return run(button, on: Target(entry: entry, item: nil)) }
            return run(seen: entry)
        }
        if let button {
            return call(button, of: entry, text)
        }
        switch entry.spot.mainAct {
        case .sheet:
            pushFirst(entry.id, moving: true, query: text)
        default:
            run(seen: entry)
        }
    }

    public var marksSlash: Bool {
        slash != nil && openSheetID == nil && form == nil
    }

    public var slashPlaceholder: String? {
        guard let slash, slash.text.isEmpty, let shown = selectedEntry else { return nil }
        return commands.button(of: shown)?.placeholder
    }

    var slashHint: HintWords.Group? {
        guard let slash, openSheetID == nil, form == nil, menu == nil, let entry = selectedEntry, entry.role == .command else { return nil }
        let button = commands.button(of: entry)
        guard !slash.text.isEmpty || button != nil else { return nil }
        let title = button?.title ?? entry.state.title
        return HintWords.Group(key: "⏎", words: slash.text.isEmpty ? title : "\(title) \"\(slash.text)\"")
    }

    func call(_ action: CommandAction, of entry: Entry, _ text: String, onCard: Bool = false) {
        ask(action, on: Target(entry: entry, item: nil)) { [runsByID] in
            try await runsByID[entry.id]?.launch(action, search: SearchQuery(text: text), onCard: onCard)
        }
    }

    func completeSlash() -> Bool {
        guard let slash, let entry = selectedEntry, let word = commands.word(of: entry) else { return false }
        takeQuery("\(slash.lead)/\(word) \(slash.tail.trimmingCharacters(in: .whitespaces))")
        return true
    }
}
