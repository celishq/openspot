import OpenspotCore
import SwiftUI

struct SettingsSheetTitle: View {
    let title: String
    let line: String

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
            Text(title)
                .font(SpotType.settingsTitle)
            Text(line)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension View {
    func settingsSheet() -> some View {
        padding(SpotTokens.settingsSheetPadding)
            .frame(width: SpotTokens.settingsSheetWidth, alignment: .leading)
    }
}
