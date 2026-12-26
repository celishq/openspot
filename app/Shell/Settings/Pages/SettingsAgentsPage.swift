import OpenspotCore
import SwiftUI

struct SettingsAgentsPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        let rows = book.rows.rows(in: .agents)
        let agents = rows.filter { $0.key == "agent-access" }
        let terminal = rows.filter { $0.key != "agent-access" }
        title(of: .agents)
        Section {
            lines(agents) { row in
                VStack(alignment: .leading, spacing: SpotTokens.pageRowGap) {
                    if !book.agents.isEmpty {
                        HStack(spacing: SpotTokens.pageRowGap) {
                            ForEach(book.agents) { agent in
                                if let logo = agent.logo {
                                    LogoTile(logo: logo, side: SpotTokens.pageRowTile)
                                        .help(logo.title)
                                        .accessibilityLabel(logo.title)
                                }
                            }
                        }
                    }
                    setting(row.title, row.detail ?? "") { value(of: row) }
                }
                .settingsTarget(row.item, of: book)
            }
        } footer: {
            Text("Openspot adds a skill for your agents, and lets Codex write to your spots folder. Turn this on only for agents you trust.")
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        if !terminal.isEmpty {
            group("Terminal") { lines(terminal) { settingLine($0) } }
        }
    }
}
