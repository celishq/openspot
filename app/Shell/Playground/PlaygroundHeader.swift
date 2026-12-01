import OpenspotCore
import SwiftUI

struct PlaygroundHeader: View {
    let playground: Playground

    var body: some View {
        let page = playground.page
        HStack(alignment: .center, spacing: SpotTokens.settingsCompactGap) {
            PlaygroundTile(kind: page.place.kind, side: SpotTokens.settingsCompactTile)
            VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
                Text(page.title)
                    .font(SpotType.settingsHeader)
                    .lineLimit(1)
                if !page.detail.isEmpty {
                    Text(page.detail)
                        .font(SpotType.settingsPageLine)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !page.keys.isEmpty {
                    MarkFill.text(page.keys)
                        .textRenderer(MarkFill(fill: SpotTheme.ink.opacity(SpotTheme.track).color))
                        .font(SpotType.detail)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            if page.place.kind == .mine {
                Button("Remove", role: .destructive) { playground.remove(page.place) }
            }
        }
        .padding(.horizontal, SpotTokens.playgroundHeaderPadding)
        .padding(.vertical, SpotTokens.padding)
    }
}
