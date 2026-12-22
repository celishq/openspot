import OpenspotCore
import SwiftUI

struct LookOwnSpots: View {
    let model: SpotsModel
    let shelf: ThemeShelf
    @State private var query = ""
    @State private var found: [(entry: SpotsModel.Entry, name: String)] = []

    var body: some View {
        let own = Set(shelf.own.map { LookTarget($0).spot ?? $0 })
        VStack(alignment: .leading, spacing: SpotTokens.pageLookBlockGap) {
            LookSearchField(prompt: "Search Spots", text: $query)
            if found.isEmpty, !query.isEmpty {
                Text("No spot is named \(query).")
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
            }
            let mine = found.filter { own.contains($0.entry.id) }
            if !mine.isEmpty, query.isEmpty {
                section("Own Look", mine, own: own)
            }
            section(query.isEmpty ? "All Spots" : "Results", query.isEmpty ? found.filter { !own.contains($0.entry.id) } : found, own: own)
        }
        .task(id: query) { find() }
        .task(id: model.entries.count) { find() }
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [(entry: SpotsModel.Entry, name: String)], own: Set<String>) -> some View {
        if !items.isEmpty {
            LookBlock(title: title) {
                grid(items, own: own)
            }
        }
    }

    private func grid(_ items: [(entry: SpotsModel.Entry, name: String)], own: Set<String>) -> some View {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.width(columns: SpotSize.wide.columns) * SpotTokens.pageLookSpotLeast), spacing: SpotTokens.pageRowGap, alignment: .top)], spacing: SpotTokens.pageRowGap) {
                ForEach(items, id: \.entry.id) { item in
                    LookSpotTile(entry: item.entry, name: item.name, model: model, isOwn: own.contains(item.entry.id))
                }
            }
    }

    private func find() {
        let words = query.trimmingCharacters(in: .whitespaces)
        found = model.entries
            .filter { $0.role == .card }
            .map { (entry: $0, name: $0.spot.name) }
            .filter { words.isEmpty || $0.name.localizedStandardContains(words) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
