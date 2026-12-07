import OpenspotCore
import SwiftUI

struct SpotArrangeStore: View {
    let store: Store
    let drag: StoreDrag
    let width: CGFloat

    var body: some View {
        let tile = SpotTokens.arrangeStoreTile
        let count = max(Int((width + SpotTokens.columnGap) / (tile.width + SpotTokens.columnGap)), 1)
        VStack(alignment: .leading, spacing: 0) {
            Text("Openspot Store")
                .font(SpotType.strong)
                .padding(.horizontal, SpotTokens.arrangeRegionPadding)
                .frame(height: SpotTokens.arrangeStoreHead)
            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(tile.width), spacing: SpotTokens.columnGap), count: count), alignment: .leading, spacing: SpotTokens.rowGap) {
                    ForEach(store.cards) { card in
                        ArrangeStoreTile(store: store, card: card, drag: drag)
                    }
                }
                .padding(.horizontal, SpotTokens.arrangeRegionPadding)
                .padding(.bottom, SpotTokens.arrangeRegionPadding)
            }
            .overlay {
                if store.cards.isEmpty, !store.query.isEmpty {
                    Text("No spot in the store matches.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .environment(\.spotDrawsGlass, false)
        .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
        .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
    }
}

private struct ArrangeStoreTile: View {
    let store: Store
    let card: StoreCard
    let drag: StoreDrag
    @State private var previewRect = CGRect.zero
    private nonisolated static let space = "arrange-store-tile"

    var body: some View {
        let tile = SpotTokens.arrangeStoreTile
        let size = card.samples.size
        let frame = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        VStack(spacing: SpotTokens.wordsGap) {
            preview(scale: min(1, tile.width / frame.width, tile.height / frame.height))
                .spotShown(drag.carry?.id != card.id)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.space)) }) { previewRect = $0 }
                .frame(width: tile.width, height: tile.height)
            HStack(spacing: SpotTokens.wordsGap) {
                Text(card.spot.name)
                    .lineLimit(1)
                if card.mark != nil {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
            .font(SpotType.detail)
        }
        .contentShape(Rectangle())
        .onTapGesture { Task { await store.open(card.id, isModal: true) } }
        .accessibilityAddTraits(.isButton)
        .coordinateSpace(name: Self.space)
        .gesture(DragGesture(coordinateSpace: .named(Self.space))
            .onChanged { value in if let point = StoreDrag.pointer { drag.move(card, to: point, grab: grab(at: value.startLocation)) } }
            .onEnded { _ in drag.drop(store) })
    }

    @ViewBuilder
    private func preview(scale: CGFloat) -> some View {
        if card.samples.drawsCard {
            StoreCardPreview(spot: card.spot, face: card.samples.face, size: card.samples.size, scale: scale)
        } else {
            SettingsSpotIcon(spot: card.spot, side: SpotTokens.storePreviewIcon)
        }
    }

    private func grab(at start: CGPoint) -> CGPoint {
        guard previewRect.width > 0, previewRect.height > 0 else { return StoreCarry.centre }
        return CGPoint(x: (start.x - previewRect.minX) / previewRect.width, y: (start.y - previewRect.minY) / previewRect.height)
    }
}
