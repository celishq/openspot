import OpenspotCore
import SwiftUI

struct SettingsAgentsPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        title(of: .agents)
        Section {
            lines(book.rows.rows(in: .agents)) { row in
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
    }
}
