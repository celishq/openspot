import OpenspotCore
import SwiftUI

struct HubDropCover: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        let area = model.hub.pane.dropArea(in: size)
        ZStack {
            if let drop = model.hubDrop {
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .spotGlass(.regular, in: SpotRoundShape(SurfaceEdge.window.inner(by: SpotTokens.hubSidebarInset)))
                .transition(.opacity)
            }
        }
        .frame(width: area.width, height: area.height)
        .offset(x: area.minX, y: area.minY)
        .allowsHitTesting(false)
    }
}
