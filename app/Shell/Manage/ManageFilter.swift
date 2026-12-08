import OpenspotCore
import SwiftUI

struct ManageFilter: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        if manage.foldsSources {
            Menu {
                Picker("Source", selection: Binding(get: { manage.place }, set: { model.open(place: $0) })) {
                    ForEach(manage.places, id: \.self) { place in
                        Label(place.title, systemImage: place.symbol).tag(place)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Label(manage.place.title, systemImage: manage.place.symbol)
                    .labelStyle(.iconOnly)
                    .font(SpotType.manageSwitchIcon)
            }
            .menuIndicator(.hidden)
            .help("Source")
            .accessibilityLabel("Source")
        } else {
            HStack(spacing: 0) {
                ForEach(manage.places, id: \.self) { place in
                    ManageIconButton(title: place.title, symbol: place.symbol, isOn: place == manage.place, count: place.isAlert ? manage.items(of: place).count : 0) {
                        model.open(place: place)
                    }
                }
            }
        }
    }
}
