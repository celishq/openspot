import OpenspotCore
import SwiftUI

struct SpotArrangePages: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        ZStack {
            if model.isSettingsShown {
                ArrangeDim { model.closeSettings() }
            }
            if let store = model.arrangeStore, store.isModal, store.page != nil {
                ArrangeDim { model.closeStorePage() }
                StoreView(store: store, model: model, drawsModal: true)
                    .modifier(ArrangePageSurface())
            }
            if let store = model.arrangeStore, let ask = store.ask {
                StoreAskView(store: store, ask: ask)
                    .modifier(ArrangePageSurface())
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

private struct ArrangeDim: View {
    let close: () -> Void

    var body: some View {
        SpotTheme.arrangeCover
            .contentShape(Rectangle())
            .onTapGesture(perform: close)
            .transition(.opacity)
    }
}

private struct ArrangePageSurface: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
            .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
            .transition(.opacity)
    }
}
