import OpenspotCore
import SwiftUI

struct ManageDetails: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        if manage.place == .account {
            SettingsView(model: model, hasSidebar: false)
        } else if let item = manage.pickedItem {
            switch item.kind {
            case .page, .row:
                SettingsView(model: model, hasSidebar: false)
            case .spot:
                VStack(spacing: 0) {
                    Picker("Page", selection: Binding(get: { manage.tab }, set: { model.show(tab: $0) })) {
                        ForEach(ManageTab.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                    .frame(height: SpotTokens.pageHeader)
                    if manage.tab == .settings {
                        SettingsView(model: model, hasSidebar: false)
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

    @ViewBuilder
    private func about(_ id: String) -> some View {
        if let store = model.arrangeStore, store.page?.id == id {
            StoreView(store: store, model: model, drawsModal: true, fills: true)
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
