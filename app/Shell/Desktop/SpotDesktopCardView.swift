import OpenspotCore
import SwiftUI

struct SpotDesktopCardView: View {
    let model: SpotsModel
    let id: String
    let size: SpotSize
    let hover: DesktopHover
    let onDrag: () -> Void
    let onDrop: () -> Void

    var body: some View {
        if let entry = model.card(id: id) {
            SpotCardView(
                entry: entry, size: size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false,
                model: model, place: .detached(id), onTap: { model.pressDesktopCard(id) }
            )
            .gesture(DragGesture(minimumDistance: SpotTokens.dragStart, coordinateSpace: .global).onChanged { _ in onDrag() }.onEnded { _ in onDrop() })
            .overlay(alignment: .bottomTrailing) { DesktopHandle(size: size, isOffered: model.sizes(of: entry).count > 1, hover: hover) }
            .padding(SpotTokens.desktopMarkRoom)
            .modifier(DesktopSight(model: model, id: id))
            .id(SpotLoadedTheme.shared.layout)
        }
    }
}

private struct DesktopHandle: View {
    let size: SpotSize
    let isOffered: Bool
    let hover: DesktopHover

    var body: some View {
        let isShown = isOffered && hover.isPointed
        SpotResizeHandle(size: size)
            .spotShown(isShown)
            .animation(SpotMotion.fade(isShown: isShown), value: isShown)
    }
}

private struct DesktopSight: ViewModifier {
    let model: SpotsModel
    let id: String

    func body(content: Content) -> some View {
        content
            .environment(\.spotIsShown, true)
            .environment(\.spotMoves, model.runs.desktopInSight.contains(id))
    }
}
