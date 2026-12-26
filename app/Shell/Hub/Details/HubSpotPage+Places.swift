import OpenspotCore
import SwiftUI

extension HubSpotPage {
    @ViewBuilder
    var places: some View {
        let rows = book.rows.placeRows(of: standing.id, hasPanel: item.place?.hasPanelSwitch == true)
        if !rows.isEmpty {
            group("Where It Shows") {
                ForEach(rows) { placeLine($0) }
            }
        }
    }

    @ViewBuilder
    var search: some View {
        let rows = book.rows.searchRows(of: standing.id)
        let alias = book.rows.aliasRow(of: standing.id)
        if !rows.isEmpty || alias != nil {
            group("Search") {
                let search = rows.first { $0.place == .search }
                let isSearchOff = search?.toggle.map { !book.value(of: $0).isOn } == true
                ForEach(rows) { row in
                    placeLine(row)
                        .disabled(row.place == .searchItems && isSearchOff)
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
            SettingTextField(row: row, book: book, isBoxed: true)
        }
        .disabled(isSearchOff)
        .settingsTarget(row.item, of: book)
        .modifier(PointedRow(isPointed: { [model] in model.hub.session.pointedPlace?.row == .alias && !isSearchOff }, point: { [model] isOver in
            if isOver { model.pointAlias() } else { model.leaveAlias() }
        }))
    }

    private func placeLine(_ row: SpotPlaceRow) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            Text(row.title)
                .lineLimit(1)
            if let info = row.place.info {
                SettingsInfo(text: info)
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            placeSwitch(row)
        }
        .help(row.toggle?.title ?? row.title)
        .settingsTarget(row.toggle?.item ?? row.id, of: book)
        .modifier(PointedRow(isPointed: { [model] in model.hub.session.pointedPlace?.place == row.place }, point: { [model] isOver in
            if isOver { model.pointPlace(row.place) } else { model.leavePlace(row.place) }
        }))
    }

    @ViewBuilder
    private func placeSwitch(_ row: SpotPlaceRow) -> some View {
        switch row {
        case .panel:
            switchToggle(SpotPlace.panel.name, isOn: Binding(get: { item.place == .onPanel }, set: { [model] in model.setOnPanel($0, of: [item.id]) }))
        case .place(_, let toggle):
            switchToggle(toggle.title, isOn: Binding(get: { book.value(of: toggle).isOn }, set: { on in act { await $0.set(toggle, on: on) } }))
        }
    }
}
