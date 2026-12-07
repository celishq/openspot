import OpenspotCore
import SwiftUI

struct SpotArrangeStore: View {
    let model: SpotsModel
    let store: Store
    let drag: StoreDrag
    let columns: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Openspot Store")
                .font(SpotType.strong)
                .padding(.horizontal, SpotTokens.arrangeRegionPadding)
                .frame(height: SpotTokens.arrangeStoreHead)
            ScrollView(showsIndicators: false) {
                ZStack(alignment: .topLeading) {
                    ForEach(store.placements, id: \.index) { placement in
                        if store.cards.indices.contains(placement.index) {
                            ArrangeStoreTile(model: model, store: store, card: store.cards[placement.index], size: placement.size, drag: drag)
                                .offset(x: placement.rect.minX, y: placement.rect.minY)
                        }
                    }
                }
                .frame(width: SpotTokens.width(columns: columns), height: (store.placements.map(\.rect.maxY).max() ?? 0) + SpotTokens.arrangeStoreHead, alignment: .topLeading)
                .padding(.horizontal, SpotTokens.arrangeRegionPadding)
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
        .onAppear { store.lay(columns: columns) }
        .onChange(of: columns) { store.lay(columns: columns) }
    }
}

private struct ArrangeStoreTile: View {
    let model: SpotsModel
    let store: Store
    let card: StoreCard
    let size: SpotSize
    let drag: StoreDrag
    @State private var previewRect = CGRect.zero
    @State private var isPointed = false
    private nonisolated static let space = "arrange-store-tile"

    var body: some View {
        let frame = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        preview
            .spotShown(drag.carry?.id != card.id)
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.space)) }) { previewRect = $0 }
            .frame(width: frame.width, height: frame.height)
            .overlay(alignment: .topLeading) {
                if card.mark == nil {
                    SpotCornerButton(symbol: "arrow.down", label: "Install", corner: .leading, edge: SurfaceEdge(card: size)) { open() }
                        .spotShown(isPointed)
                        .animation(SpotMotion.fade(isShown: isPointed), value: isPointed)
                }
            }
            .contentShape(Rectangle())
            .onHover { isPointed = $0 }
            .onTapGesture { open() }
            .accessibilityAddTraits(.isButton)
            .coordinateSpace(name: Self.space)
            .gesture(DragGesture(coordinateSpace: .named(Self.space))
                .onChanged { value in if let point = StoreDrag.pointer { drag.move(card, to: point, grab: grab(at: value.startLocation)) } }
                .onEnded { _ in drag.drop(store) })
    }

    private func open() {
        model.openStorePage(card.id)
    }

    @ViewBuilder
    private var preview: some View {
        if card.samples.drawsCard {
            StoreCardPreview(spot: card.spot, face: card.samples.face, size: card.samples.size, scale: 1)
        } else {
            VStack(spacing: SpotTokens.wordsTileGap) {
                SettingsSpotIcon(spot: card.spot, side: SpotTokens.arrangeStoreIcon)
                Text(card.spot.name)
                    .font(SpotType.detail)
                    .lineLimit(1)
            }
        }
    }

    private func grab(at start: CGPoint) -> CGPoint {
        guard previewRect.width > 0, previewRect.height > 0 else { return StoreCarry.centre }
        return CGPoint(x: (start.x - previewRect.minX) / previewRect.width, y: (start.y - previewRect.minY) / previewRect.height)
    }
}
