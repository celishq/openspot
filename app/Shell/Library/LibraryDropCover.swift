import OpenspotCore
import SwiftUI

struct LibraryDropCover: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        let drop = model.libraryDrop
        let area = model.manage.dropArea(in: size)
        ZStack {
            if let drop {
                SpotRoundShape(SurfaceEdge.window.inner(by: SpotTokens.manageRowPadding))
                    .fill(.regularMaterial)
                    .overlay {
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
                    .transition(.opacity)
            }
        }
        .frame(width: area.width, height: area.height)
        .offset(x: area.minX, y: area.minY)
        .animation(SpotMotion.fade(isShown: drop != nil), value: drop)
        .allowsHitTesting(false)
    }
}
