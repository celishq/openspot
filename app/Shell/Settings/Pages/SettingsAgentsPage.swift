import OpenspotCore
import SwiftUI

struct SettingsAgentsPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        ForEach(book.rows.groups(in: .agents)) { part in
            if let title = part.title {
                group(title) { lines(part.rows) { settingLine($0) } }
            } else {
                agents(part.rows)
            }
        }
    }

    private func agents(_ rows: [SettingRow]) -> some View {
        Section {
            lines(rows) { row in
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
                    HStack(spacing: SpotTokens.pageValueGap) {
                        titled(row.title, row.detail ?? "")
                        SettingsInfo(text: "Openspot adds a skill for your agents, and lets Codex write to your spots folder. Then ask for a spot in any folder, such as “make a spot that shows my open pull requests”.")
                        Spacer(minLength: SpotTokens.pageValueGap)
                        value(of: row)
                    }
                }
                .settingsTarget(row.item, of: book)
            }
        }
    }
}
