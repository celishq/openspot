import OpenspotCore
import SwiftUI

struct ManageFactStrip: View {
    let facts: StoreFacts
    let showsRuns: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            cell("Author", facts.author, facts.isSigned ? "Signed" : "")
            Divider()
            cell("Version", facts.version, facts.date ?? "")
            Divider()
            cell("Size", facts.size, facts.files)
            if showsRuns {
                Divider()
                cell("Runs", facts.runs, facts.runsLine)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, SpotTokens.settingsGroupGap)
    }

    private func cell(_ name: String, _ value: String, _ line: String) -> some View {
        VStack(spacing: SpotTokens.settingsLineGap) {
            Text(name)
                .font(SpotType.settingsCap)
                .foregroundStyle(.secondary)
            Text(value)
                .font(SpotType.settingsGroup)
                .lineLimit(1)
            Text(line)
                .font(SpotType.settingsLine)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, SpotTokens.settingsGroupGap)
        .frame(maxWidth: .infinity)
    }
}
