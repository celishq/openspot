import OpenspotCore
import SwiftUI

extension SettingsView {
    func placesGroup(_ standing: SpotStanding, _ rows: SettingRows.Group) -> some View {
        let tiles = rows.rows.compactMap { row in SpotPlace.tiles.first(where: { $0.key == row.key }).map { (row, $0) } }
        return group(rows.id) {
            ForEach(tiles, id: \.0.id) { row, place in
                placeLine(row, place)
                    .disabled(place == .searchItems && tiles.contains { $0.1 == .search && !book.value(of: $0.0).isOn })
            }
        }
    }

    private func placeLine(_ row: SettingRow, _ place: SpotPlace) -> some View {
        let isKey = row.kind == .key
        let isOn = isKey ? !book.value(of: row).caps.isEmpty : book.value(of: row).isOn
        return HStack(spacing: SpotTokens.settingsValueGap) {
            rowTile(row)
            Text(place.name)
                .lineLimit(1)
            if let info = place.info {
                SettingsInfo(text: info)
            }
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            if place == .float {
                Button("Try") { model.float(row.spot) }
            }
            if isKey {
                keycaps(row)
            } else {
                switchToggle(row.title, isOn: Binding(get: { isOn }, set: { on in act { await $0.set(row, on: on) } }))
            }
        }
        .contentShape(Rectangle())
        .onHover { [model] isOver in isOver ? model.previewPlace(place) : model.leavePlace(place) }
        .help(row.title)
    }
}
