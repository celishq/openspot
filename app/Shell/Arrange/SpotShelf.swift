import OpenspotCore
import SwiftUI

struct SpotShelf: View {
    let model: SpotsModel
    let layout: ShelfLayout
    let width: CGFloat

    var body: some View {
        ScrollView(showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                ForEach(model.shelf.inSight, id: \.entry.id) { card in
                    ShelfCardView(model: model, card: card)
                }
            }
            .frame(width: width, height: layout.height, alignment: .topLeading)
            .padding(.vertical, SpotTokens.scrollFadeLength)
        }
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }, action: { _, offset in
            model.shelf.scrolled(to: offset)
        })
        .mask(ShelfFade(height: layout.room))
    }
}

private struct ShelfCardView: View {
    let model: SpotsModel
    let card: ShelfCard

    var body: some View {
        SpotCardView(entry: card.entry, size: card.size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model, onTap: {})
            .equatable()
            .modifier(ShelfCarry(model: model, id: card.entry.id))
            .offset(x: card.rect.minX, y: card.rect.minY)
            .gesture(drag(of: card.entry.id))
    }

    private func drag(of id: String) -> some Gesture {
        DragGesture(coordinateSpace: .named(SpotArrangeView.space))
            .onChanged { value in
                var still = Transaction()
                still.tracksVelocity = false
                withTransaction(still) { model.dragShelfSpot(id, by: value.translation) }
            }
            .onEnded { model.dropShelfSpot(by: $0.translation) }
    }
}

private struct ShelfCarry: ViewModifier {
    let model: SpotsModel
    let id: String

    func body(content: Content) -> some View {
        content.opacity(model.pin?.id == id || model.landing == id ? MotionTokens.hiddenOpacity : 1)
    }
}

private struct ShelfFade: View {
    let height: CGFloat

    var body: some View {
        let edge = min(SpotTokens.scrollFadeLength / max(height, 1), 0.5)
        LinearGradient(stops: [
            .init(color: .clear, location: 0),
            .init(color: SpotTheme.mask, location: edge),
            .init(color: SpotTheme.mask, location: 1 - edge),
            .init(color: .clear, location: 1),
        ], startPoint: .top, endPoint: .bottom)
    }
}
