import OpenspotCore
import SwiftUI

extension SettingsView {
    var developerPage: some View {
        let rows = book.rows.rows(in: .developer)
        return Group {
            title(of: .developer)
            let plain = book.rows.singleRows(in: .developer)
            if !plain.isEmpty {
                group(nil) { lines(plain) { settingLine($0) } }
            }
            ForEach(rows.filter { $0.kind == .list }) { list($0) }
        }
    }

    private func list(_ row: SettingRow) -> some View {
        group(row.title) {
            let servers = book.rows.defaults(of: row)
            if !servers.isEmpty {
                SettingsDefaultLine(servers: servers, book: book)
            }
            SettingItemsView(model: model, row: row, items: book.listItems(of: row))
        }
        .settingsTarget(row.item, of: book)
    }
}
