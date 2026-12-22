import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    func openItGroup(_ rows: [SpotOpenRow], alias: SettingRow?, _ item: HubListItem) -> some View {
        if !rows.isEmpty || alias != nil {
            group("Open It") {
                ForEach(rows) { row in
                    openLine(row, item)
                        .disabled(row.place == .searchItems && rows.contains { $0.place == .search && $0.toggle.map { !book.value(of: $0).isOn } == true })
                        .modifier(PointedRow(isPointed: { [model] in row.place != nil && model.hub.session.pointedPlace?.place == row.place }, point: { [model] isOver in
                            guard let place = row.place else { return }
                            if isOver { model.pointPlace(place) } else { model.leavePlace(place) }
                        }))
                }
                if let alias {
                    aliasLine(alias)
                }
            }
        }
    }

    private func aliasLine(_ row: SettingRow) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            Text(row.title)
            SettingsInfo(text: "A short word that puts this spot first when you type it in the search.")
            Spacer(minLength: SpotTokens.pageTrailingGap)
            value(of: row)
        }
        .settingsTarget(row.item, of: book)
    }

    private func openLine(_ row: SpotOpenRow, _ item: HubListItem) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            Text(row.title)
                .lineLimit(1)
            if let info = row.place?.info {
                SettingsInfo(text: info)
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            if row.place == .float, let key = row.key {
                Button("Try") { model.float(key.spot) }
            }
            if let key = row.key {
                keycaps(key)
            }
            if row.isPanel {
                switchToggle(SpotPlace.panel.name, isOn: Binding(get: { item.panel == .on }, set: { [model] in model.setOnPanel($0, of: [item.id]) }))
            } else if let toggle = row.toggle {
                switchToggle(toggle.title, isOn: Binding(get: { book.value(of: toggle).isOn }, set: { on in act { await $0.set(toggle, on: on) } }))
            }
        }
        .help(row.key?.title ?? row.toggle?.title ?? row.title)
    }
}
