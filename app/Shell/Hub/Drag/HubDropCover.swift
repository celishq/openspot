import OpenspotCore
import SwiftUI

struct HubDropCover: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        HubCover(shown: model.hubDrop, area: model.hub.dropArea(in: size)) { drop in
            VStack(spacing: SpotTokens.pageHeroGap) {
                Image(systemName: drop.symbol)
                    .font(SpotType.pageEmptySymbol)
                Text(drop.title)
                    .font(SpotType.pageHero)
                if let detail = drop.detail {
                    Text(detail)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
        }
    }
}
