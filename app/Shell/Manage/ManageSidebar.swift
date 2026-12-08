import OpenspotCore
import SwiftUI

struct ManageSidebar: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        let smart = manage.places.filter(\.isSmart)
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                    if !smart.isEmpty {
                        heading("Smart")
                        ForEach(smart, id: \.self) { row($0) }
                    }
                    heading("Locations")
                    ForEach(manage.places.filter { !$0.isSmart }, id: \.self) { row($0) }
                }
                .padding(SpotTokens.manageRowPadding)
            }
            Divider()
            ManageAccountRow(model: model, isPicked: manage.pickedItem?.kind == .account)
                .padding(SpotTokens.manageRowPadding)
        }
    }

    private func row(_ place: ManagePlace) -> some View {
        let manage = model.manage
        let count = place.isAlert ? manage.items(of: place).count : 0
        return ManagePlaceRow(model: model, place: place, count: count, isPicked: manage.place == place)
    }

    private func heading(_ words: String) -> some View {
        Text(words)
            .font(SpotType.settingsCap)
            .foregroundStyle(.secondary)
            .padding(.horizontal, SpotTokens.manageRowPadding)
            .padding(.top, SpotTokens.manageHeadTop)
    }
}
