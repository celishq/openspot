import OpenspotCore
import SwiftUI

struct ManageFilter: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        Picker("Show", selection: Binding(get: { manage.place }, set: { model.open(place: $0) })) {
            ForEach(manage.places, id: \.self) { place in
                Text(title(of: place)).tag(place)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, SpotTokens.manageTileGap)
        .padding(.vertical, SpotTokens.manageRowPadding)
    }

    private func title(of place: ManagePlace) -> String {
        let count = place.isAlert ? model.manage.items(of: place).count : 0
        return count > 0 ? "\(place.title) (\(count))" : place.title
    }
}
