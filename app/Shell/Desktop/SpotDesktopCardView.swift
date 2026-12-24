import OpenspotCore
import SwiftUI

struct SpotDesktopCardView: View {
    let model: SpotsModel
    let id: String
    let size: SpotSize
    let onDrag: () -> Void
    let onDrop: () -> Void

    var body: some View {
        if let entry = model.card(id: id) {
            SpotCardView(
                entry: entry, size: size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false,
                model: model, place: .detached(id), onTap: { model.pressDesktopCard(id) }
            )
            .gesture(DragGesture(minimumDistance: SpotTokens.dragStart, coordinateSpace: .global).onChanged { _ in onDrag() }.onEnded { _ in onDrop() })
            .modifier(DesktopSight(model: model, id: id))
            .id(SpotLoadedTheme.shared.layout)
        }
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
