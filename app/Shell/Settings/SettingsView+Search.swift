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
                        Toggle("", isOn: Binding(get: { source.isOn }, set: { model.setSearch($0, of: source.id) }))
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
                    model.orderSearch(ids)
                }
            }
            if !model.hiddenRows.isEmpty {
                group("Hidden") {
                    ForEach(model.hiddenRows) { row in
                        let source = sources.first { $0.id == row.spot }
                        HStack(spacing: SpotTokens.settingsRowGap) {
                            if let source { SettingsSpotIcon(spot: source.spot, side: SpotTokens.settingsRowTile) }
                            titled(row.title, source?.name ?? row.spot)
                            Spacer(minLength: SpotTokens.settingsTrailingGap)
                            Button("Show in Search") { model.showInSearch(row) }
                                .controlSize(.small)
                        }
                    }
                }
            }
        }
    }
}
