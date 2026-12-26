import OpenspotCore
import SwiftUI

struct SettingsServersPage: SettingsPageView {
    let model: SpotsModel

    private static let serverGroups = [
        (key: "registries", prompts: ["example.com"], add: "Add Registry"),
        (key: "stores", prompts: ["wss://relay.example.com", "https://blossom.example.com"], add: "Add Store"),
        (key: "channels-server", prompts: ["api.example.com"], add: "Use")
    ]

    var body: some View {
        let rows = book.rows.rows(in: .servers)
        return Group {
            title(of: .servers)
            ForEach(Self.serverGroups, id: \.key) { server in
                if let row = rows.first(where: { $0.key == server.key }) {
                    SettingsListGroup(row: row, book: book, prompts: server.prompts, add: server.add)
                }
            }
        }
    }
}
