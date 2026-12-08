import OpenspotCore
import SwiftUI

struct ManageListHeader: View {
    let columns: Int

    var body: some View {
        HStack(spacing: SpotTokens.settingsGroupGap) {
            Text("Name")
                .padding(.leading, SpotTokens.manageListIcon + SpotTokens.settingsGroupGap)
            Spacer(minLength: 0)
            ForEach(Array(["Location", "Size", "On Panel", "Running"].prefix(columns).enumerated()), id: \.offset) { index, words in
                column(words, width: ManageColumns.widths[index])
            }
        }
        .font(SpotType.settingsCap)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 2 * SpotTokens.manageRowPadding)
        .frame(height: SpotTokens.manageListHeader)
    }

    private func column(_ words: String, width: CGFloat) -> some View {
        Text(words)
            .lineLimit(1)
            .frame(width: width, alignment: .leading)
    }
}
