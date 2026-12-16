import Foundation

extension SettingsBook {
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

    func remember(_ rows: [SettingRow], named name: String) {
        let befores = rows.map { ($0, raw(of: $0)) }
        undo.registerUndo(withTarget: self) { book in
            book.note = SettingsNote(words: "\(book.undo.isUndoing ? "Undid" : "Redid") \(name)")
            book.remember(rows, named: name)
            Task { await book.restore(befores) }
        }
        undo.setActionName(name)
    }

    public func rename(_ row: SettingRow, to title: String) async {
        guard let id = row.action, !title.isEmpty, title != row.title else { return }
        remember(action: row, item: row.item, named: "Rename")
        await run(ActionCall.add(KeptAction(spot: row.spot, id: id, title: title)), as: "action add")
    }

    public func drop(_ row: SettingRow) async {
        guard let id = row.action else { return }
        remember(action: row, item: row.item, named: "Remove \(row.title)")
        await run(ActionCall.remove(spot: row.spot, id: id), as: "action remove")
    }

    private func remember(action row: SettingRow?, item: String, named name: String) {
        undo.registerUndo(withTarget: self) { book in
            book.note = SettingsNote(words: "\(book.undo.isUndoing ? "Undid" : "Redid") \(name)")
            let now = book.rows.row(item)
            book.remember(action: now, item: item, named: name)
            Task { await book.restore(action: row, over: now) }
        }
        undo.setActionName(name)
    }

    private func restore(action row: SettingRow?, over now: SettingRow?) async {
        guard let row, let id = row.action else {
            if let now, let id = now.action { await run(ActionCall.remove(spot: now.spot, id: id), as: "action remove") }
            return
        }
        let icon = row.icon == spots.standing(row.spot)?.spot.picture ? nil : row.icon
        await run(ActionCall.add(KeptAction(spot: row.spot, id: id, title: row.title, icon: icon)), as: "action add")
        if let key = row.value, !key.isEmpty { await write(row, to: key) }
    }

    func remember(theme name: String?) {
        guard let name else { return }
        undo.registerUndo(withTarget: self) { book in
            book.note = SettingsNote(words: "\(book.undo.isUndoing ? "Undid" : "Redid") Theme")
            book.remember(theme: book.looks.first(where: \.isUsed)?.name)
            Task { await book.run(ThemeCall.use(name), as: "theme use") }
        }
        undo.setActionName("Theme")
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
