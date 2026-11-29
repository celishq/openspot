import OpenspotCore
import SwiftUI

extension SettingsView {
    var searchPage: some View {
        let sources = model.searchSources
        return Group {
            title(of: .search)
            group("Order") {
                ForEach(sources) { source in
                    HStack(spacing: SpotTokens.settingsRowGap) {
                        SettingsSpotIcon(spot: source.spot, side: SpotTokens.settingsRowTile)
                        titled(source.name, "")
                        Spacer(minLength: SpotTokens.settingsTrailingGap)
                        Toggle("", isOn: Binding(get: { source.isOn }, set: { model.changeSearch(.turn(source.id, isOn: $0)) }))
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                    .contextMenu {
                        Button("Move Up") { model.moveSearch(source.id, by: -1) }
                            .disabled(source.id == sources.first?.id)
                        Button("Move Down") { model.moveSearch(source.id, by: 1) }
                            .disabled(source.id == sources.last?.id)
                    }
                }
                .onMove { from, to in
                    var ids = sources.map(\.id)
                    ids.move(fromOffsets: from, toOffset: to)
                    model.changeSearch(.order(ids))
                }
            }
            let hiding = model.hiddenSources
            if !hiding.isEmpty {
                group("Hidden") {
                    ForEach(hiding) { source in
                        ForEach(source.hidden) { row in
                            HStack(spacing: SpotTokens.settingsRowGap) {
                                SettingsSpotIcon(spot: source.spot, side: SpotTokens.settingsRowTile)
                                titled(row.title, source.name)
                                Spacer(minLength: SpotTokens.settingsTrailingGap)
                                Button("Show in Search") { model.changeSearch(.unhide(spot: row.spot, run: row.run)) }
                                    .controlSize(.small)
                            }
                        }
                    }
                }
            }
        }
    }
}
