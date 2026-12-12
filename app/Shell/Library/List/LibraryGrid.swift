import OpenspotCore
import SwiftUI

struct LibraryGrid: View {
    let model: SpotsModel

    var body: some View {
        let library = model.library
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.libraryTileLeast, maximum: SpotTokens.libraryTile), spacing: SpotTokens.libraryTileGap, alignment: .top)], alignment: .leading, spacing: SpotTokens.libraryTileGap) {
                ForEach(library.groups) { group in
                    Section {
                        if !group.isFolded {
                            ForEach(group.items) { item in
                                LibraryTile(model: model, item: item, isPicked: library.chosen.contains(item.id))
                            }
                        }
                    } header: {
                        if !group.title.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                LibrarySectionHead(model: model, group: group)
                                if group.state == .empty {
                                    StoreEmpty(model: model)
                                } else if let state = group.state {
                                    LibraryStoreState(state: state)
                                }
                            }
                        }
                    }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.vertical, SpotTokens.libraryTileGap, for: .scrollContent)
        .contentMargins(.horizontal, SpotTokens.libraryMargin, for: .scrollContent)
        .modifier(LibraryScroll(library: library))
        .overlay {
            if library.isEmpty {
                Text("No spots here")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
