import OpenspotCore
import SwiftUI

extension SettingsView {
    var developerPage: some View {
        let rows = book.rows.rows(in: .developer)
        let groups = ["registries", "stores", "alerts-server"]
        return Group {
            title(of: .developer)
            let plain = rows.filter { !groups.contains($0.key) }
            if !plain.isEmpty {
                group(nil) { lines(plain) { settingLine($0) } }
            }
            if let row = rows.first(where: { $0.key == "registries" }) {
                SettingsListGroup(row: row, book: book, prompts: ["example.com"], add: "Add Registry")
            }
            if let row = rows.first(where: { $0.key == "stores" }) {
                SettingsListGroup(row: row, book: book, prompts: ["wss://relay.example.com", "https://blossom.example.com"], add: "Add Store")
            }
            if let row = rows.first(where: { $0.key == "alerts-server" }) {
                SettingsListGroup(row: row, book: book, prompts: ["api.example.com"], add: "Use")
            }
        }
    }
}
