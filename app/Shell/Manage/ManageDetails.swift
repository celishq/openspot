import OpenspotCore
import SwiftUI

struct ManageDetails: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        let manage = model.manage
        if manage.place == .account {
            settings
        } else if let item = manage.pickedItem {
            switch item.kind {
            case .page, .row:
                settings
            case .spot:
                VStack(spacing: 0) {
                    SpotSegments("Page", selection: Binding(get: { manage.tab }, set: { model.show(tab: $0) }), options: ManageTab.allCases.map { ($0.title, $0) })
                        .frame(height: SpotTokens.pageHeader)
                    if manage.tab == .settings {
                        settings
                    } else {
                        about(item.id)
                    }
                }
            case .store:
                about(item.id)
            }
        } else {
            Text("No spot picked")
                .foregroundStyle(.secondary)
        }
    }

    private var settings: some View {
        SettingsView(model: model)
            .environment(\.spotDrawsGlass, drawsGlass)
    }

    @ViewBuilder
    private func about(_ id: String) -> some View {
        if let store = model.arrangeStore, store.page?.id == id {
            StoreView(store: store, model: model)
                .environment(\.spotDrawsGlass, drawsGlass)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
