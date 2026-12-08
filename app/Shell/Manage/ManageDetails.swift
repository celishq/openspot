import OpenspotCore
import SwiftUI

struct ManageDetails: View {
    let model: SpotsModel
    let drawsGlass: Bool

    var body: some View {
        if let item = model.manage.pickedItem {
            Group {
                switch item.kind {
                case .page, .account, .row, .spot:
                    SettingsView(model: model, inspected: item)
                case .store:
                    ManageStorePage(model: model, item: item)
                }
            }
            .contentMargins(.top, SpotTokens.manageContentTop, for: .scrollContent)
            .environment(\.spotDrawsGlass, drawsGlass)
        } else {
            Text("No spot picked")
                .foregroundStyle(.secondary)
        }
    }
}
