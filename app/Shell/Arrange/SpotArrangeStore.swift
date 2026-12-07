import OpenspotCore
import SwiftUI

struct SpotArrangeStore: View {
    let model: SpotsModel
    let store: Store
    let drag: StoreDrag
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Openspot Store")
                .font(SpotType.strong)
                .padding(.horizontal, SpotTokens.arrangeRegionPadding)
                .frame(height: SpotTokens.arrangeStoreHead)
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SpotTokens.pageTileGap), count: columns), spacing: SpotTokens.pageTileGap) {
                    ForEach(store.cards) { card in
                        StoreTile(store: store, card: card, drag: drag, model: model)
                    }
                }
                .padding(.horizontal, SpotTokens.arrangeRegionPadding)
                .padding(.bottom, SpotTokens.arrangeStoreHead)
            }
            .overlay {
                if store.cards.isEmpty, !store.query.isEmpty {
                    Text("No spot in the store matches.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: width)
        .environment(\.spotDrawsGlass, false)
    }

    private var columns: Int {
        max(Int((width - 2 * SpotTokens.arrangeRegionPadding + SpotTokens.pageTileGap) / (SpotTokens.arrangeStoreTileMin + SpotTokens.pageTileGap)), 1)
    }
}
