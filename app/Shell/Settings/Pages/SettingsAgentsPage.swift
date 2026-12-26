import OpenspotCore
import SwiftUI

struct SettingsAgentsPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        let rows = book.rows.rows(in: .agents)
        let agents = rows.filter { $0.key == "agent-access" }
        let terminal = rows.filter { $0.key != "agent-access" }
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
        if !terminal.isEmpty {
            group("Terminal") { lines(terminal) { settingLine($0) } }
        }
    }
}
