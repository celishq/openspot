import OpenspotCore
import SwiftUI

struct SpotArrangePages: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        ZStack {
            if model.isSettingsShown {
                ArrangeDim { model.closeSettings() }
                SettingsView(model: model)
                    .frame(width: SpotTokens.settingsWindowSize.width, height: SpotTokens.settingsWindowSize.height)
                    .modifier(ArrangePageSurface())
            }
            if let page = model.spotPage {
                ArrangeDim { model.closeSpotPage() }
                SpotPageView(model: model, page: page)
                    .modifier(ArrangePageSurface())
            } else if let store = model.arrangeStore, store.isModal, store.page != nil {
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

private struct SpotPageView: View {
    let model: SpotsModel
    let page: SpotPage

    var body: some View {
        VStack(spacing: 0) {
            if model.hasSpot(page.id) {
                Picker("Page", selection: Binding(get: { page.tab }, set: { model.show(tab: $0) })) {
                    Text("Settings").tag(SpotPage.Tab.settings)
                    Text("About").tag(SpotPage.Tab.about)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .frame(height: SpotTokens.pageHeader)
            }
            switch page.tab {
            case .settings:
                SettingsView(model: model, hasSidebar: false)
            case .about:
                if let store = model.arrangeStore, store.page?.id == page.id {
                    StoreView(store: store, model: model, drawsModal: true, cancel: { model.closeSpotPage() })
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(width: SpotTokens.settingsWindowSize.width, height: SpotTokens.settingsWindowSize.height + SpotTokens.pageHeader)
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
