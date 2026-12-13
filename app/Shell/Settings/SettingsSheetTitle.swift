import OpenspotCore
import SwiftUI

struct SettingsSheetTitle: View {
    let title: String
    let line: String

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageTitleGap) {
            Text(title)
                .font(SpotType.pageTitle)
            Text(line)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension View {
    func settingsSheet() -> some View {
        padding(SpotTokens.pageSheetPadding)
            .frame(width: SpotTokens.pageSheetWidth, alignment: .leading)
    }
}
