import OpenspotCore
import SwiftUI

struct SpotShelf: View {
    let model: SpotsModel
    let layout: ShelfLayout
    let width: CGFloat

    var body: some View {
        let spots = model.shelf.spots
        ScrollView(showsIndicators: false) {
            ZStack(alignment: .topLeading) {
                ForEach(cards(of: spots), id: \.id) { card in
                    ShelfCard(model: model, entry: spots[card.index], size: layout.sizes[card.index], rect: layout.rects[card.index], drag: drag(of: card.id))
                }
            }
            .frame(width: width, height: layout.height, alignment: .topLeading)
            .padding(.vertical, SpotTokens.scrollFadeLength)
        }
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }, action: { _, offset in
            model.shelf.scrolled(to: offset)
        })
        .mask(ShelfFade(height: layout.band.upperBound - layout.band.lowerBound))
    }

    private func cards(of spots: [SpotsModel.Entry]) -> [(index: Int, id: String)] {
        model.shelf.inSight.filter { spots.indices.contains($0) && layout.rects.indices.contains($0) }.map { ($0, spots[$0].id) }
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

private struct ShelfCard<Drag: Gesture>: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize
    let rect: CGRect
    let drag: Drag

    var body: some View {
        SpotCardView(entry: entry, size: size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model, onTap: {})
            .equatable()
            .modifier(ShelfCarry(model: model, id: entry.id))
            .offset(x: rect.minX, y: rect.minY)
            .gesture(drag)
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
