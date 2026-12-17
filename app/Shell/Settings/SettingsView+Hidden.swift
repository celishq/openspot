import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    func hiddenGroup(of standing: SpotStanding) -> some View {
        let rows = model.hiddenSources.first { $0.id == standing.id }?.hidden ?? []
        if !rows.isEmpty {
            group("Hidden from Search") {
                ForEach(rows) { hiddenLine($0, "") }
            }
        }
    }

    @ViewBuilder
    var allHiddenGroup: some View {
        let sources = model.hiddenSources
        if !sources.isEmpty {
            group("Hidden from Search") {
                ForEach(sources) { source in
                    ForEach(source.hidden) { hiddenLine($0, source.name) }
                }
            }
        }
    }

    private func hiddenLine(_ row: HiddenRow, _ line: String) -> some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            titled(row.title, line)
            Spacer(minLength: SpotTokens.pageTrailingGap)
            Button("Show in Search") { model.changeSearch(.unhide(spot: row.spot, run: row.run)) }
        }
    }
}
