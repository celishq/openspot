import OpenspotCore
import SwiftUI

struct ManageListHeader: View {
    var body: some View {
        HStack(spacing: SpotTokens.settingsGroupGap) {
            Text("Name")
                .padding(.leading, SpotTokens.manageListIcon + SpotTokens.settingsGroupGap)
            Spacer(minLength: 0)
            column("Location", width: SpotTokens.manageLocationColumn)
            column("Size", width: SpotTokens.manageShortColumn)
            column("On Panel", width: SpotTokens.manageShortColumn)
            column("Running", width: SpotTokens.manageShortColumn)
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
