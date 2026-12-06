import OpenspotCore
import SwiftUI

extension StoreView {
    @ViewBuilder
    var placePage: some View {
        let source = store.place.source
        title(.heading, EmptyView(), store.title, placeLine(source)) {}
        if let source, store.state(of: source) == .unfetched {
            empty("wifi.exclamationmark", "Cannot Reach \(source.name)", "Openspot cannot reach GitHub for this store yet. Try again, or remove the store.") {
                Button("Remove") { Task { await store.removeSource(source) } }
                Button("Try Again") { Task { await store.retry(source) } }
                    .buttonStyle(.borderedProminent)
            }
        } else if let source, store.state(of: source) == .gone {
            empty("folder.badge.questionmark", "Folder Not Found", "Openspot cannot find \(source.url.path). Locate the folder, or remove the store. The spots you got from it stay.") {
                Button("Remove") { Task { await store.removeSource(source) } }
                Button("Locate…") {
                    Task {
                        guard let folder = await SpotFolderPick.pick() else { return }
                        await store.locate(source, at: folder)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        } else if store.cards.isEmpty {
            empty(store.query.isEmpty ? "square.dashed" : "magnifyingglass", store.query.isEmpty ? "No Spots Yet" : "No Results for “\(store.query)”", store.query.isEmpty ? "The spots of this place show here." : "No spot here matches. Check the spelling, or look in another place.") {
                ForEach(store.elsewhere, id: \.self) { place in
                    Button("Look in \(place.source?.name ?? "My spots")") { store.choose(place) }
                }
                if !store.query.isEmpty {
                    Button("Clear Search") { store.search("") }
                }
            }
        } else if source != nil {
            tiles {
                ForEach(store.cards) { card in StoreTile(store: store, card: card, drag: drag) }
            }
        } else {
            ForEach(store.groups) { shelf in
                group(shelf.title) {
                    lines(shelf.cards) { card in cardLine(card) }
                }
            }
        }
    }

    private func placeLine(_ source: StoreSource?) -> String {
        guard let source else { return "" }
        return source.isBuiltIn ? "Spots made to show what Openspot can do." : source.address
    }

    private func cardLine(_ card: StoreCard) -> some View {
        row(action: { Task { await store.open(card.id) } }) {
            SettingsSpotIcon(spot: card.spot, side: SpotTokens.settingsRowTile)
            titled(card.spot.name, card.spot.subtitle ?? " ")
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            Text(card.author ?? "Unsigned")
                .foregroundStyle(.secondary)
            switch card.mark {
            case .update:
                Button("Update") { Task { await store.update(card.id) } }
            case .edited:
                Text("Edited")
                    .foregroundStyle(.secondary)
            case .core, .installed, nil:
                EmptyView()
            }
            chevron
        }
        .contextMenu { StoreSpotMenu(store: store, model: model, id: card.id, spot: card.spot, isCore: card.mark == .core, opens: true) }
    }
}
