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
                        Button("Open Page") { model.openItem(item.id) }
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

    func storeInspector(_ item: ManageItem, _ spot: Spot) -> some View {
        Group {
            bare {
                SettingsStage(look: book.looks.first(where: \.isUsed), wallpaper: blurredWallpaper, height: SpotTokens.settingsStageHeight) { box in
                    if let samples = item.samples, samples.drawsCard {
                        StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: ManageTile.scale(of: samples.size, in: box))
                    } else {
                        ManageTileIcon(spot: spot)
                    }
                }
                .modifier(ManageItemDrag(model: model, id: item.id))
            }
            title(.card, SettingsSpotIcon(spot: spot, side: SpotTokens.settingsCompactTile), item.title, item.line) {}
            facts(of: item)
            bare {
                HStack {
                    Button("Open Page") { model.openItem(item.id) }
                    Spacer(minLength: 0)
                    if item.isInstalled {
                        Text("Installed")
                            .foregroundStyle(.secondary)
                    } else {
                        Button("Get") { model.getPicked() }
                            .buttonStyle(.borderedProminent)
                            .disabled(model.arrangeStore?.page?.id != item.id)
                    }
                }
            }
        }
    }
}
