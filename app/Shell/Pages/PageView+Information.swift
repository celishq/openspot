import OpenspotCore
import SwiftUI

extension PageView {
    @ViewBuilder
    func canDoGroup(_ page: StorePage) -> some View {
        if !page.sentences.isEmpty {
            group("What It Can Do") {
                ForEach(page.sentences, id: \.words) { sentence in
                    HStack(spacing: SpotTokens.settingsRowGap) {
                        SettingsTile(symbol: sentence.symbol, color: sentence.access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: SpotTokens.settingsRowTile)
                        Text(sentence.words)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    @ViewBuilder
    func summary(_ page: StorePage) -> some View {
        if let summary = page.summary {
            bare {
                Text(summary)
                    .font(SpotType.settingsPageLine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
            }
        }
    }
}
