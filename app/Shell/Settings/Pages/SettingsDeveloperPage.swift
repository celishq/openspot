import OpenspotCore
import SwiftUI

struct SettingsDeveloperPage: SettingsPageView {
    let model: SpotsModel

    private static let serverGroups = [
        (key: "registries", prompts: ["example.com"], add: "Add Registry"),
        (key: "stores", prompts: ["wss://relay.example.com", "https://blossom.example.com"], add: "Add Store"),
        (key: "channels-server", prompts: ["api.example.com"], add: "Use")
    ]

    var body: some View {
        let rows = book.rows.rows(in: .developer)
        let plain = rows.filter { row in !Self.serverGroups.contains { $0.key == row.key } }
        return Group {
            title(of: .developer)
            if !plain.isEmpty {
                group(nil) { lines(plain) { settingLine($0) } }
            }
            ForEach(Self.serverGroups, id: \.key) { server in
                if let row = rows.first(where: { $0.key == server.key }) {
                    SettingsListGroup(row: row, book: book, prompts: server.prompts, add: server.add)
                }
            }
        }
    }
}
