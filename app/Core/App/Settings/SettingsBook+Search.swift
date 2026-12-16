import Foundation

extension SettingsBook {
    public static let searchSpot = Spot(
        id: "openspot/settings", name: "Settings", url: URL(fileURLWithPath: "/"), kind: .list, symbol: "gearshape", icon: .file(Bundle.main.bundlePath),
        subtitle: "Permissions, spots, keys, look and account", isFound: false, isOnPanel: false
    )

    func readRows() {
        guard let api = model?.runs.api else { return }
        rowsRead?.cancel()
        rowsRead = Task { [weak self] in
            guard let rows = try? await api.settingRows(), !Task.isCancelled else { return }
            self?.take(rows: rows)
        }
    }

    func take(rows: [SettingRow]) {
        let items = rows.filter { !isPress($0) }.map { row in
            SpotItem(title: row.title, subtitle: row.detail, run: row.item, picture: Icon(text: row.icon), place: row.name)
        }
        guard items != searchRows.all else { return }
        searchRows.replace(items)
        model?.searchRowsChanged()
    }

    private func isPress(_ row: SettingRow) -> Bool {
        guard row.kind == .key, let sole = model?.entries.first(where: { $0.id == row.spot && $0.item == nil })?.spot.mainCommand else { return false }
        return row.key == GlobalKey.Act.command(sole).setting
    }

    static func place(of item: SpotItem) -> SettingsPlace {
        .row(item.run)
    }
}
