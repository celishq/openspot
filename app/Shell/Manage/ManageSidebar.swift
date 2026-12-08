import OpenspotCore
import SwiftUI

struct ManageSidebar: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                    row(.openspot)
                    heading("Your spots")
                    ForEach(manage.places.filter { !$0.isStore && $0 != .openspot }, id: \.self) { row($0) }
                    heading("Openspot Store")
                    ForEach(manage.places.filter(\.isStore), id: \.self) { row($0) }
                }
                .padding(SpotTokens.manageRowPadding)
            }
            Divider()
            ManageAccountRow(model: model, isPicked: manage.place == .account)
                .padding(SpotTokens.manageRowPadding)
        }
    }

    private func row(_ place: ManagePlace) -> some View {
        let manage = model.manage
        let count = place.isCounted || place.isAlert ? manage.items(of: place).count : 0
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
