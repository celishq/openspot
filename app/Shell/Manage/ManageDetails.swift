import OpenspotCore
import SwiftUI

struct ManageDetails: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        let manage = model.manage
        if let item = manage.pickedItem {
            switch item.kind {
            case .page, .account, .row:
                settings(item)
            case .spot:
                VStack(spacing: 0) {
                    ManageTabBar(model: model)
                    if manage.tab == .settings {
                        settings(item)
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

    private func settings(_ item: ManageItem) -> some View {
        SettingsView(model: model, inspected: item)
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
