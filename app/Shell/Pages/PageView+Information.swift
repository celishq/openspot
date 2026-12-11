import OpenspotCore
import SwiftUI

extension PageView {
    @ViewBuilder
    func canDoGroup(_ page: StorePage) -> some View {
        if !page.sentences.isEmpty {
            group("What It Can Do") {
                ForEach(page.sentences, id: \.words) { sentence in
                    HStack(spacing: SpotTokens.settingsRowGap) {
                        let tile = SettingsTile(symbol: sentence.symbol, color: sentence.access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: SpotTokens.settingsRowTile)
                        if let owner = sentence.owner {
                            UseOwnerTile(owner: owner, fallback: tile)
                        } else {
                            tile
                        }
                        VStack(alignment: .leading, spacing: SpotType.lineGap) {
                            Text(sentence.words)
                            if let detail = sentence.detail {
                                Text(detail)
                                    .font(SpotType.detail)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }
}
