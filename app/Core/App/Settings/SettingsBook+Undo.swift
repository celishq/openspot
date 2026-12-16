import Foundation

extension SettingsBook {
    typealias Restore = @MainActor () async -> Void

    public func reset(spot id: String) async {
        let changed = rows.rows(of: id).filter { $0.kind != .secret && !(raw(of: $0) ?? "").isEmpty }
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
        guard isOpen else { return answer }
        await read()
        guard keptActions(of: spot) != before else { return answer }
        remember(named: name, from: { [self] in await restore(before, of: spot) }) { $0.restoring(actionsOf: spot) }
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
        remember(named: name) { $0.restoring(actionsOf: spot) }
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

    private func restoring(actionsOf spot: String) -> Restore {
        let before = keptActions(of: spot)
        return { [self] in await restore(before, of: spot) }
    }

    private func keptActions(of spot: String) -> [KeptAction: String] {
        let actions = spots.standing(spot)?.spot.commands ?? []
        return Dictionary(rows.actionRows(of: spot).compactMap { row in
            actions.first { $0.id == row.action }.map { (KeptAction(spot: spot, id: $0.id, title: $0.title, icon: $0.icon, value: $0.value), raw(of: row) ?? "") }
        }) { first, _ in first }
    }

    private func restore(_ before: [KeptAction: String], of spot: String) async {
        await read()
        let now = keptActions(of: spot)
        for action in now.keys where !before.keys.contains(where: { $0.id == action.id }) {
            await run(ActionCall.remove(spot: spot, id: action.id), as: "action remove")
        }
        for (action, key) in before {
            let old = now.first { $0.key.id == action.id }
            if old?.key != action {
                if let old = old?.key, action.icon == nil && old.icon != nil || action.value == nil && old.value != nil {
                    await run(ActionCall.remove(spot: spot, id: action.id), as: "action remove")
                }
                await run(ActionCall.add(action), as: "action add")
            }
            if let row = rows.actionRows(of: spot).first(where: { $0.action == action.id }), raw(of: row) ?? "" != key {
                if key.isEmpty { await erase(row) } else { await write(row, to: key) }
            }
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
