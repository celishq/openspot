import OpenspotCore
import SwiftUI

extension HubSpotPage {
    @ViewBuilder
    var places: some View {
        let rows = settings.places
        let hasPanel = item.place?.hasPanelSwitch == true
        if hasPanel || !rows.isEmpty {
            group(SpotSettings.Part.places.title) {
                if hasPanel { panelLine }
                ForEach(rows) { placeLine($0) }
            }
        }
    }

    private var panelLine: some View {
        line(of: .panel, SpotPlace.panel.title, target: SpotPlace.panel.key, isOn: Binding(get: { item.place == .onPanel }, set: { [model] in model.setOnPanel($0, of: [item.id]) }))
    }

    @ViewBuilder
    func placeLine(_ row: SettingRow) -> some View {
        if let place = row.place {
            line(of: place, row.title, target: row.item, isOn: Binding(get: { book.value(of: row).isOn }, set: { on in act { await $0.set(row, on: on) } }))
        }
    }

    private func line(of place: SpotPlace, _ title: String, target: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            Text(place.name)
                .lineLimit(1)
            if let info = place.info {
                SettingsInfo(text: info)
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            switchToggle(title, isOn: isOn)
        }
        .help(title)
        .settingsTarget(target, of: book)
        .modifier(PointedRow(isPointed: { [model] in model.hub.session.pointedPlace?.place == place }, point: { [model] isOver in
            if isOver { model.pointPlace(place) } else { model.leavePlace(place) }
        }))
    }
}
