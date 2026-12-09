import OpenspotCore
import SwiftUI

struct LibraryDropCover: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        LibraryCover(shown: model.libraryDrop, area: model.library.dropArea(in: size)) { drop in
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
