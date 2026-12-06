import Foundation

extension SettingsBook {
    public static let searchSpot = Spot(
        id: "openspot/settings", name: "Openspot", url: URL(fileURLWithPath: "/"), kind: .list, symbol: "gearshape", icon: .file(Bundle.main.bundlePath),
        subtitle: "Permissions, spots, keys, look and account", isFound: false, isOnPanel: false
    )

    static let window = SpotItem(title: "Settings", subtitle: "Permissions, spots, keys, look and account", run: "", picture: .file(Bundle.main.bundlePath), keywords: ["preferences", "access", "keys", "look", "account"])

    func readRows() {
        guard let api = model?.runs.api else { return }
        rowsRead?.cancel()
        rowsRead = Task { [weak self] in
            guard let rows = try? await api.settingRows(), !Task.isCancelled else { return }
            self?.take(rows: rows)
        }
    }

    func take(rows: [SettingRow]) {
        let items = [Self.window] + rows.filter { !isPress($0) }.map { row in
            SpotItem(title: row.title, subtitle: row.detail, run: row.item, picture: Icon(text: row.icon), place: row.name)
        }
        guard items != searchRows.all else { return }
        searchRows.replace(items)
        model?.searchRowsChanged()
    }

    private func isPress(_ row: SettingRow) -> Bool {
        guard row.kind == .key, let sole = model?.entries.first(where: { $0.id == row.spot && $0.item == nil })?.spot.soleCommand else { return false }
        return row.key == GlobalKey.Act.command(sole).setting
    }

    static func place(of item: SpotItem) -> SettingsPlace? {
        item.run.isEmpty ? nil : .row(item.run)
    }
}

extension SettingsBook {
    public func openFirst() {
        if let access = found.accesses.first {
            go(.accessOf(access.id))
        } else if let standing = found.standings.first {
            go(.spotOf(standing.id))
        } else if let row = found.rows.first {
            reveal(row)
        }
    }
}
