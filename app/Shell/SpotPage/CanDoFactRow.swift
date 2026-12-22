import OpenspotCore
import SwiftUI

struct CanDoFactRow: View {
    let fact: CanDoFact

    var body: some View {
        HStack(alignment: .top, spacing: SpotTokens.pageRowGap) {
            tile
            words
        }
    }

    @ViewBuilder var tile: some View {
        let tile = IconTile(symbol: fact.symbol, color: fact.access.map(SpotTheme.settings) ?? SpotTheme.settings(.general), side: SpotTokens.pageRowTile)
        if let owner = fact.owner {
            UseOwnerTile(owner: owner, fallback: tile)
        } else {
            tile
        }
    }

    var words: some View {
        VStack(alignment: .leading, spacing: SpotType.lineGap) {
            Text(fact.words)
            if let detail = fact.detail {
                Text(detail)
                    .font(SpotType.detail)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: SpotTokens.pageRowTile)
        .fixedSize(horizontal: false, vertical: true)
    }
}
