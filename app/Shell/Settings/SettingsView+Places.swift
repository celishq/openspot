import OpenspotCore
import SwiftUI

extension SettingsView {
    static let placesSpace = "places"

    func placesGroup(_ standing: SpotStanding, _ rows: SettingRows.Group) -> some View {
        let tiles = rows.rows.compactMap { row in SpotPlace.tiles.first(where: { $0.key == row.key }).map { (row, $0) } }
        return group(rows.id) {
            VStack(spacing: 0) {
                ForEach(Array(tiles.enumerated()), id: \.element.0.id) { index, tile in
                    let (row, place) = tile
                    if index > 0 {
                        Divider()
                    }
                    placeLine(row, place)
                        .disabled(place == .searchItems && tiles.contains { $0.1 == .search && !book.value(of: $0.0).isOn })
                        .padding(.vertical, SpotTokens.settingsPlaceLineInset)
                        .onGeometryChange(for: ClosedRange<CGFloat>.self, of: { $0.frame(in: .named(Self.placesSpace)).minY...$0.frame(in: .named(Self.placesSpace)).maxY }) { placeRows.keep(place, at: $0) }
                }
            }
            .coordinateSpace(.named(Self.placesSpace))
            .contentShape(Rectangle())
            .onContinuousHover(coordinateSpace: .named(Self.placesSpace)) { phase in
                switch phase {
                case .active(let point): model.previewPlace(placeRows.place(at: point.y))
                case .ended: model.previewPlace(nil)
                }
            }
            .padding(.vertical, -SpotTokens.settingsPlaceLineInset)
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
        .help(row.title)
    }

    @ViewBuilder
    func openItGroup(_ rows: [SpotOpenRow], _ item: ManageItem) -> some View {
        if !rows.isEmpty {
            group("Open It") {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 {
                            Divider()
                        }
                        openLine(row, item)
                            .disabled(row.place == .searchItems && rows.contains { $0.place == .search && $0.toggle.map { !book.value(of: $0).isOn } == true })
                            .padding(.vertical, SpotTokens.settingsPlaceLineInset)
                            .onGeometryChange(for: ClosedRange<CGFloat>.self, of: { $0.frame(in: .named(Self.placesSpace)).minY...$0.frame(in: .named(Self.placesSpace)).maxY }) { range in
                                if let place = row.place, place != .panel { placeRows.keep(place, at: range) }
                            }
                    }
                }
                .coordinateSpace(.named(Self.placesSpace))
                .contentShape(Rectangle())
                .onContinuousHover(coordinateSpace: .named(Self.placesSpace)) { phase in
                    switch phase {
                    case .active(let point): model.previewPlace(placeRows.place(at: point.y))
                    case .ended: model.previewPlace(nil)
                    }
                }
                .padding(.vertical, -SpotTokens.settingsPlaceLineInset)
            }
        }
    }

    private func openLine(_ row: SpotOpenRow, _ item: ManageItem) -> some View {
        HStack(spacing: SpotTokens.settingsValueGap) {
            Text(row.title)
                .lineLimit(1)
            if let info = row.place?.info {
                SettingsInfo(text: info)
            }
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            if row.place == .float, let key = row.key {
                Button("Try") { model.float(key.spot) }
            }
            if let key = row.key {
                keycaps(key)
            }
            if row.isPanel {
                switchToggle(SpotPlace.panel.name, isOn: Binding(get: { item.isOnPanel }, set: { [model] in $0 ? model.addPickedToPanel() : model.removePickedFromPanel() }))
            } else if let toggle = row.toggle {
                switchToggle(toggle.title, isOn: Binding(get: { book.value(of: toggle).isOn }, set: { on in act { await $0.set(toggle, on: on) } }))
            }
        }
        .help(row.key?.title ?? row.toggle?.title ?? row.title)
    }
}
