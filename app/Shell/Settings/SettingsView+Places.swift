import OpenspotCore
import SwiftUI

extension SettingsView {
    nonisolated static let placesSpace = "places"

    @ViewBuilder
    func openItGroup(_ rows: [SpotOpenRow], _ item: LibraryListItem) -> some View {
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

    private func openLine(_ row: SpotOpenRow, _ item: LibraryListItem) -> some View {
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
                switchToggle(SpotPlace.panel.name, isOn: Binding(get: { item.panel == .on }, set: { [model] in model.setOnPanel($0, of: [item.id]) }))
            } else if let toggle = row.toggle {
                switchToggle(toggle.title, isOn: Binding(get: { book.value(of: toggle).isOn }, set: { on in act { await $0.set(toggle, on: on) } }))
            }
        }
        .help(row.key?.title ?? row.toggle?.title ?? row.title)
    }
}
