import Foundation

extension SettingsBook {
    typealias Restore = @MainActor () async -> Void

    public func reset(spot id: String) async {
        let changed = rows.rows(of: id).filter { $0.kind != .secret && !(raw(of: $0) ?? "").isEmpty && !($0.isPanelShortcut && raw(of: $0) == $0.default) }
        guard !changed.isEmpty else { return }
        remember(changed, named: "Reset to Defaults")
        note = SettingsNote(words: "Reset \(spots.standing(id)?.title ?? id) to its defaults")
        for row in changed { await erase(row) }
    }

    public func dropNote(_ id: UUID) {
        if note?.id == id { note = nil }
    }

    public func rename(_ row: SettingRow, to title: String) async {
        guard let id = row.action, !title.isEmpty, title != row.title else { return }
        remember(actionsOf: row.spot, named: "Rename")
        await run(ActionCall.add(KeptAction(spot: row.spot, id: id, title: title)), as: "action add")
    }

    public func drop(_ row: SettingRow) async {
        guard let id = row.action else { return }
        remember(actionsOf: row.spot, named: "Remove \(row.title)")
        await run(ActionCall.remove(spot: row.spot, id: id), as: "action remove")
    }

    func change(actionsOf spot: String, named name: String, by change: () async throws -> CallAnswer) async rethrows -> CallAnswer {
        let before = keptActions(of: spot)
        let answer = try await change()
        if case .form = answer { return answer }
        guard isOpen, keptActions(of: spot) != before else { return answer }
        remember(named: name, from: restoring(before)) { $0.restoring($0.keptActions(of: spot)) }
        return answer
    }

    func remember(_ rows: [SettingRow], named name: String) {
        remember(named: name) { book in
            let befores = rows.map { ($0, book.raw(of: $0)) }
            return { await book.restore(befores) }
        }
    }

    func rememberTheme() {
        guard looks.contains(where: \.isUsed) else { return }
        remember(named: "Theme") { book in
            let name = book.looks.first(where: \.isUsed)?.name
            return { if let name { await book.run(ThemeCall.use(name), as: "theme use") } }
        }
    }

    private func remember(actionsOf spot: String, named name: String) {
        remember(named: name) { $0.restoring($0.keptActions(of: spot)) }
    }

    private func remember(named name: String, from before: Restore? = nil, _ now: @escaping @MainActor (SettingsBook) -> Restore) {
        let restore = before ?? now(self)
        undo.registerUndo(withTarget: self) { book in
            book.note = SettingsNote(words: "\(book.undo.isUndoing ? "Undid" : "Redid") \(name)")
            book.remember(named: name, now)
            Task { await restore() }
        }
        undo.setActionName(name)
    }

    private func keptActions(of spot: String) -> KeptActions? {
        model?.config.keptActions(of: spot)
    }

    private func restoring(_ before: KeptActions?) -> Restore {
        { [self] in
            if let before { await run(ActionCall.restore(before), as: "action restore") }
        }
    }

    private func raw(of row: SettingRow) -> String? {
        pending[row.item] ?? rows.row(row.item)?.value ?? row.value
    }

    private func restore(_ befores: [(SettingRow, String?)]) async {
        for (row, value) in befores {
            if let value, !value.isEmpty { await write(row, to: value) } else { await erase(row) }
        }
    }
}
