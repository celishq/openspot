import OpenspotCore
import SwiftUI

extension SettingsView {
    func placesGroup(_ standing: SpotStanding, _ rows: SettingRows.Group) -> some View {
        let tiles = rows.rows.compactMap { row in SpotPlace.tiles.first(where: { $0.key == row.key }).map { (row, $0) } }
        return group(rows.id) {
            ViewThatFits(in: .horizontal) {
                placeGrid(tiles, across: tiles.count, of: standing)
                placeGrid(tiles, across: 2, of: standing)
                placeGrid(tiles, across: 1, of: standing)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, SpotTokens.settingsRowGap)
        }
    }

    private func placeGrid(_ tiles: [(SettingRow, SpotPlace)], across: Int, of standing: SpotStanding) -> some View {
        Grid(alignment: .top, horizontalSpacing: SpotTokens.pageTileGap, verticalSpacing: SpotTokens.pageTileGap) {
            ForEach(Array(stride(from: 0, to: tiles.count, by: max(across, 1))), id: \.self) { start in
                GridRow {
                    ForEach(tiles[start..<min(start + across, tiles.count)], id: \.0.id) { row, place in
                        placeTile(row, place, of: standing)
                            .disabled(place == .searchItems && tiles.contains { $0.1 == .search && !book.value(of: $0.0).isOn })
                    }
                }
            }
        }
    }

    private func placeTile(_ row: SettingRow, _ place: SpotPlace, of standing: SpotStanding) -> some View {
        let isKey = row.kind == .key
        let isOn = isKey ? !book.value(of: row).caps.isEmpty : book.value(of: row).isOn
        let example = model.entry(standing.id)
        return VStack(spacing: SpotTokens.settingsLookWords) {
            SettingsPlacePicture(place: place, spot: standing.spot, isOn: isOn, theme: book.looks.first(where: \.isUsed), wallpaper: wallpaper, exampleSize: example.map { CGSize(width: SpotTokens.width(columns: $0.size.columns), height: SpotTokens.height(rows: $0.size.rows)) } ?? CGSize(width: SpotTokens.settingsPlaceWindowIcon, height: SpotTokens.settingsPlaceWindowIcon)) {
                if let example {
                    SpotCardView(entry: example, size: example.size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
                        .allowsHitTesting(false)
                } else {
                    SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsPlaceWindowIcon)
                }
            }
                .clipShape(SpotRoundShape(radius: SpotTokens.settingsPlaceRadius))
                .contentShape(Rectangle())
                .onTapGesture { if isKey { book.startRecording(row) } else { act { await $0.set(row, on: !isOn) } } }
                .accessibilityHidden(true)
            HStack(spacing: SpotTokens.settingsLookWords) {
                Text(place.name)
                    .lineLimit(1)
                if let info = place.info {
                    SettingsInfo(text: info)
                }
            }
            if isKey {
                keycaps(row)
            } else {
                switchToggle(row.title, isOn: Binding(get: { isOn }, set: { on in act { await $0.set(row, on: on) } }))
            }
        }
        .frame(minWidth: SpotTokens.settingsPlaceMinWidth, idealWidth: SpotTokens.settingsPlaceMinWidth, maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(place.name)
        .help(row.title)
    }
}
