import OpenspotCore
import SwiftUI

struct ManageSidebar: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        let smart = manage.places.filter(\.isSmart)
        List(selection: Binding(get: { manage.place }, set: { if let place = $0 { model.open(place: place) } })) {
            if !smart.isEmpty {
                Section("Smart") {
                    ForEach(smart, id: \.self) { row($0) }
                }
            }
            Section("Locations") {
                ForEach(manage.places.filter { !$0.isSmart }, id: \.self) { row($0) }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ManageAccountRow(model: model, isPicked: manage.pickedItem?.kind == .account)
                .padding(SpotTokens.manageRowPadding)
        }
    }

    private func row(_ place: ManagePlace) -> some View {
        let count = place.isAlert ? model.manage.items(of: place).count : 0
        return Label(place.title, systemImage: place.symbol)
            .badge(count)
            .tag(place)
    }
}
