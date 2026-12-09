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

    func remember(theme name: String?) {
        guard let name else { return }
        undo.registerUndo(withTarget: self) { book in
            book.note = SettingsNote(words: "\(book.undo.isUndoing ? "Undid" : "Redid") Theme")
            book.remember(theme: book.looks.first(where: \.isUsed)?.name)
            Task { await book.run(ThemeCommand.use(name), as: "theme use") }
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
