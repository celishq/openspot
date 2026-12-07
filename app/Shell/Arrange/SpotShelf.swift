import AppKit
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
    @State private var isPointed = false

    var body: some View {
        SpotCardView(entry: card.entry, size: card.size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model, onTap: { model.openPage(ofSpot: card.entry.id) })
            .equatable()
            .environment(\.spotDrawsGlass, false)
            .background(SpotRoundShape(SurfaceEdge(card: card.size, mark: .glass)).fill(SpotTheme.window))
            .overlay(alignment: .bottomTrailing) {
                if card.sizes.count > 1 {
                    ShelfHandle(model: model, id: card.entry.id, size: card.size, sizes: card.sizes, isPointed: isPointed)
                }
            }
            .overlay(alignment: .topLeading) {
                SpotCornerButton(symbol: "plus", label: "Add to the panel", corner: .leading, edge: SurfaceEdge(card: card.size)) {
                    model.addToPanel(card.entry.id)
                }
                .spotShown(isPointed)
                .animation(SpotMotion.fade(isShown: isPointed), value: isPointed)
            }
            .onHover { isPointed = $0 }
            .contextMenu { ShelfMenu(model: model, entry: card.entry) }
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

private struct ShelfMenu: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry

    var body: some View {
        Button("Settings") { model.openPage(ofSpot: entry.id) }
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([entry.spot.url]) }
        if model.canRemove(entry.id) {
            Divider()
            Button("Move to Trash", role: .destructive) { _ = model.act(.delete, on: entry.id) }
        }
    }
}

private struct ShelfHandle: View {
    let model: SpotsModel
    let id: String
    let size: SpotSize
    let sizes: [SpotSize]
    let isPointed: Bool

    var body: some View {
        let showsHandle = isPointed || model.resizedShelfCard == id
        SpotResizeHandle(size: size)
            .spotShown(showsHandle)
            .animation(SpotMotion.fade(isShown: showsHandle), value: showsHandle)
            .background(SpotHandleArea(model: model, id: id, size: size, sizes: sizes))
    }
}

private struct ShelfCarry: ViewModifier {
    let model: SpotsModel
    let id: String

    func body(content: Content) -> some View {
        content.spotShown(model.carried != id)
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
