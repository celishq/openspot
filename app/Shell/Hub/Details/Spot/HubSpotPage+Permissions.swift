import OpenspotCore
import SwiftUI

extension HubSpotPage {
    @ViewBuilder
    var hidden: some View {
        let rows = model.hiddenSources.first { $0.id == standing.id }?.hidden ?? []
        if !rows.isEmpty {
            group(SpotSettings.Part.hidden.title) {
                ForEach(rows) { hiddenLine($0, "") }
            }
        }
    }

    @ViewBuilder
    var permissions: some View {
        let reach = settings.reach
        if !standing.accesses.isEmpty || !reach.isEmpty {
            group(SpotSettings.Part.permissions.title) {
                lines(standing.accesses.compactMap(book.access.access)) { access in
                    if standing.lock.own.contains(access.id) {
                        accessLine(access) { SettingsAccessMark(status: access.status) }
                    } else {
                        accessLine(access)
                    }
                }
                lines(reach) { settingLine($0) }
            }
        }
    }
}
