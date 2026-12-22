import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    func openItGroup(_ rows: [SpotOpenRow], alias: SettingRow?, _ item: HubListItem) -> some View {
        if !rows.isEmpty || alias != nil {
            group("Open It") {
                let search = rows.first { $0.place == .search }
                let isSearchOff = search?.toggle.map { !book.value(of: $0).isOn } == true
                ForEach(rows) { row in
                    openLine(row, item)
                        .disabled(row.place == .searchItems && isSearchOff)
                        .modifier(PointedRow(isPointed: { [model] in row.place != nil && model.hub.session.pointedPlace?.place == row.place }, point: { [model] isOver in
                            guard let place = row.place else { return }
                            if isOver { model.pointPlace(place) } else { model.leavePlace(place) }
                        }))
                    if row.place == .search, let alias {
                        aliasLine(alias, isSearchOff: isSearchOff)
                    }
                }
                if search == nil, let alias {
                    aliasLine(alias, isSearchOff: false)
                }
            }
        }
    }

    private func aliasLine(_ row: SettingRow, isSearchOff: Bool) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            Text(row.title)
            SettingsInfo(text: "A short word that puts this spot first when you type it in the search.")
            Spacer(minLength: SpotTokens.pageTrailingGap)
            textField(row)
                .textFieldStyle(.plain)
                .padding(.horizontal, SpotTokens.pageTrailingGap)
                .frame(width: SpotTokens.pageOpenFieldWidth, height: SpotTokens.pageRecordHeight)
                .modifier(SettingsControlBox(isActive: field == row.item))
        }
        .disabled(isSearchOff)
        .settingsTarget(row.item, of: book)
        .modifier(PointedRow(isPointed: { [model] in model.hub.session.pointedPlace?.row == .alias && row.value != nil && !isSearchOff }, point: { [model] isOver in
            if isOver { model.pointAlias() } else { model.leaveAlias() }
        }))
    }

    private func openLine(_ row: SpotOpenRow, _ item: HubListItem) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            Text(row.title)
                .lineLimit(1)
            if let info = row.place?.info {
                SettingsInfo(text: info)
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            if let key = row.key {
                keycaps(key)
            }
            openControl(row, item)
                .frame(width: SpotTokens.pageSwitchWidth, alignment: .trailing)
        }
        .help(row.key?.title ?? row.toggle?.title ?? row.title)
    }

    @ViewBuilder
    private func openControl(_ row: SpotOpenRow, _ item: HubListItem) -> some View {
        if row.isPanel {
            switchToggle(SpotPlace.panel.name, isOn: Binding(get: { item.panel == .on }, set: { [model] in model.setOnPanel($0, of: [item.id]) }))
        } else if let toggle = row.toggle {
            switchToggle(toggle.title, isOn: Binding(get: { book.value(of: toggle).isOn }, set: { on in act { await $0.set(toggle, on: on) } }))
        } else if row.place == .float, let key = row.key {
            Button("Try") { model.float(key.spot) }
                .fixedSize()
        } else {
            Color.clear.frame(height: 0)
        }
    }
}
