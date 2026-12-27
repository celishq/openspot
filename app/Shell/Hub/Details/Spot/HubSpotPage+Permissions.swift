import OpenspotCore
import SwiftUI

extension HubSpotPage {
    @ViewBuilder
    var hidden: some View {
        let rows = model.searchPane.hiddenSources.first { $0.id == standing.id }?.hidden ?? []
        if !rows.isEmpty {
            group(SpotSettings.Part.hidden.title) {
                ForEach(rows) { hiddenLine($0, "") }
            }
        }
    }

    private var onlyReads: some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            IconTile(symbol: "folder", color: SpotTheme.settingsSpot(standing.id, symbol: standing.spot.symbol), side: SpotTokens.pageRowTile)
            titled("Reads the folders you list above", "\(standing.spot.name) changes nothing in them.")
        }
    }

    @ViewBuilder
    var permissions: some View {
        let reach = settings.reach
        if !standing.accesses.isEmpty || !reach.isEmpty || settings.onlyReads {
            group(SpotSettings.Part.permissions.title) {
                lines(standing.accesses.compactMap(book.access.access)) { access in
                    if standing.lock.own.contains(access.id) {
                        accessLine(access) { SettingsAccessMark(status: access.status) }
                    } else {
                        accessLine(access)
                    }
                }
                lines(reach) { settingLine($0) }
                if settings.onlyReads { onlyReads }
            }
        }
    }
}
