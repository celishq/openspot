import OpenspotCore
import SwiftUI

struct HubDropCover: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        HubCover(shown: model.hubDrop, area: model.hub.dropArea(in: size)) { drop in
            VStack(spacing: SpotTokens.settingsHeroGap) {
                Image(systemName: drop.symbol)
                    .font(SpotType.settingsEmptySymbol)
                Text(drop.title)
                    .font(SpotType.settingsHero)
                if let detail = drop.detail {
                    Text(detail)
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)
        }
    }
}
