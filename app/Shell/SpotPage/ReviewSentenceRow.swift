import OpenspotCore
import SwiftUI

struct ReviewSentenceRow: View {
    let sentence: ReviewSentence

    var body: some View {
        HStack(alignment: .top, spacing: SpotTokens.pageRowGap) {
            let tile = IconTile(symbol: sentence.symbol, color: sentence.access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: SpotTokens.pageRowTile)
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
            .frame(minHeight: SpotTokens.pageRowTile)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
