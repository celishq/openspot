import OpenspotCore
import SwiftUI

struct SpotMenuDemoLayer: View {
    let model: SpotsModel

    var body: some View {
        if let demo = model.menuDemo {
            let card = demo.card
            let frame = ActionMenuFrame(item: card, menu: demo.menu, bounds: ActionMenuFrame.bounds(under: SpotTokens.panelTop, in: SpotTokens.sevenRowFrame))
            let shown = frame.rect(of: demo.menu)
            let scale = demo.isGrown ? 1 : MotionTokens.menuStartScale
            let corner = UnitPoint(x: frame.side == .left ? 0 : 1, y: frame.stillEdge == .top ? 0 : 1)
            ZStack(alignment: .topLeading) {
                SpotSurfaceShape(rect: card, radius: SurfaceEdge(card: .wide).radius)
                    .fill(SpotTheme.ink.opacity(SpotTheme.fill))
                SpotSurface(rect: card, radius: SurfaceEdge(card: .wide).radius)
                words(of: demo.type)
                    .frame(width: card.width, height: card.height)
                    .offset(x: card.minX, y: card.minY)
                SpotSurface(rect: SpotMenuLayer.rect(shown, scaledBy: scale, from: corner), radius: SpotActionMenuView.radius * scale, glass: demo.isGrown ? 1 : 0)
                SpotActionMenuView(menu: demo.menu, frame: frame, onPress: { _ in }, selection: { [model] in model.menuDemo?.menu.selected ?? 0 })
                    .id(demo.menu.shown.map(\.title))
                    .scaleEffect(scale, anchor: corner)
                    .spotShown(demo.isGrown)
                    .offset(x: shown.minX, y: shown.minY)
            }
            .allowsHitTesting(false)
            .transition(.opacity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The menu of \(demo.type.example): \(demo.menu.shown.map(\.title).joined(separator: ", "))")
        }
    }

    private func words(of type: Thing.ContentType) -> some View {
        HStack(spacing: SpotTokens.layout.wordsGap) {
            Image(systemName: type.symbol)
                .font(SpotType.glyph)
            Text(type.example)
                .font(SpotType.title)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(SpotTheme.glassInk)
        .padding(.horizontal, SpotTokens.padding)
    }
}
