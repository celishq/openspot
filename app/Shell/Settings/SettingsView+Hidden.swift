import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    func hiddenGroup(of standing: SpotStanding) -> some View {
        let rows = model.hiddenSources.first { $0.id == standing.id }?.hidden ?? []
        if !rows.isEmpty {
            group("Hidden from Search") {
                ForEach(rows) { row in
                    HStack(spacing: SpotTokens.settingsRowGap) {
                        titled(row.title, "")
                        Spacer(minLength: SpotTokens.settingsTrailingGap)
                        Button("Show in Search") { model.changeSearch(.unhide(spot: row.spot, run: row.run)) }
                    }
                }
            }
        }
    }
}
