import OpenspotCore
import SwiftUI

extension SettingsView {
    func facts(of item: ManageItem) -> some View {
        Group {
            group("Information") {
                lines(item.facts) { fact in
                    LabeledContent(fact.name) {
                        Text(fact.value)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            if item.isYours {
                bare {
                    HStack {
                        Spacer(minLength: 0)
                        if item.hasUpdate {
                            Button("Update") { model.updatePicked() }
                        }
                        if item.isOffPanel {
                            Button("Add to Panel") { model.addPickedToPanel() }
                        } else if item.isOnPanel {
                            Button("Remove from Panel") { model.removePickedFromPanel() }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    func appHead(_ item: ManageItem) -> some View {
        switch item.kind {
        case .page(let section):
            title(.card, SettingsTile(symbol: section.symbol, color: SpotTheme.settings(section), side: SpotTokens.settingsCompactTile), item.title, item.line) {}
            facts(of: item)
        case .account:
            title(.card, ManageAccountIcon(model: model, side: SpotTokens.settingsCompactTile), item.title, item.line) {}
            facts(of: item)
        case .spot, .store, .row:
            EmptyView()
        }
    }
}
