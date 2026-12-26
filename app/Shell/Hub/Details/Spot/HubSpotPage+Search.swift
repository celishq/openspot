import OpenspotCore
import SwiftUI

extension HubSpotPage {
    @ViewBuilder
    var search: some View {
        let rows = settings.search
        let alias = settings.alias
        if !rows.isEmpty || alias != nil {
            group(SpotSettings.Part.search.title) {
                let search = rows.first { $0.place == .search }
                let isSearchOff = search.map { !book.value(of: $0).isOn } == true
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
}
