import OpenspotCore
import SwiftUI

extension SettingsView {
    func placesGroup(_ standing: SpotStanding, _ rows: SettingRows.Group) -> some View {
        let tiles = rows.rows.compactMap { row in SpotPlace.tiles.first(where: { $0.key == row.key }).map { (row, $0) } }
        let shown = tiles.first { $0.1 == shownPlace } ?? tiles.first
        return group(rows.id) {
            if let shown {
                placePicture(shown.0, shown.1, of: standing)
            }
            ForEach(tiles, id: \.0.id) { row, place in
                placeLine(row, place)
                    .disabled(place == .searchItems && tiles.contains { $0.1 == .search && !book.value(of: $0.0).isOn })
            }
        }
    }

    private func placePicture(_ row: SettingRow, _ place: SpotPlace, of standing: SpotStanding) -> some View {
        let isOn = row.kind == .key ? !book.value(of: row).caps.isEmpty : book.value(of: row).isOn
        let example = model.entry(standing.id)
        return SettingsPlacePicture(place: place, spot: standing.spot, isOn: isOn, theme: book.looks.first(where: \.isUsed), wallpaper: wallpaper, exampleSize: example.map { CGSize(width: SpotTokens.width(columns: $0.size.columns), height: SpotTokens.height(rows: $0.size.rows)) } ?? CGSize(width: SpotTokens.settingsPlaceWindowIcon, height: SpotTokens.settingsPlaceWindowIcon)) {
            if let example {
                SpotCardView(entry: example, size: example.size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
                    .allowsHitTesting(false)
            } else {
                SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsPlaceWindowIcon)
            }
        }
        .clipShape(SpotRoundShape(radius: SpotTokens.settingsPlaceRadius))
        .frame(width: SpotTokens.settingsPlacePreviewWidth)
        .frame(maxWidth: .infinity)
        .padding(.vertical, SpotTokens.settingsRowGap)
        .accessibilityHidden(true)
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
            if isKey {
                keycaps(row)
            } else {
                switchToggle(row.title, isOn: Binding(get: { isOn }, set: { on in act { await $0.set(row, on: on) } }))
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            if case .active = phase, shownPlace != place { shownPlace = place }
        }
        .simultaneousGesture(TapGesture().onEnded { if shownPlace != place { shownPlace = place } })
        .help(row.title)
    }
}
