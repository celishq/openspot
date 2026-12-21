import OpenspotCore
import SwiftUI

extension SettingsView {
    var developerPage: some View {
        let rows = book.rows.rows(in: .developer)
        return Group {
            title(of: .developer)
            let plain = rows.filter { $0.kind != .list && $0.kind != .field }
            if !plain.isEmpty {
                group(nil) { lines(plain) { settingLine($0) } }
            }
            let servers = rows.filter { $0.kind == .field }
            if !servers.isEmpty {
                group("Servers") { lines(servers) { settingLine($0) } }
            }
            if let row = rows.first(where: { $0.key == "registries" }) {
                SettingsListGroup(row: row, book: book, prompts: ["example.com"], add: "Add Registry")
            }
            if let row = rows.first(where: { $0.key == "stores" }) {
                SettingsListGroup(row: row, book: book, prompts: ["wss://relay.example.com", "https://blossom.example.com"], add: "Add Store")
            }
        }
    }
}
