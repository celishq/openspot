import OpenspotCore
import SwiftUI

struct StoreTile: View {
    let store: Store
    let card: StoreCard
    let drag: StoreDrag
    var model: SpotsModel?
    @State private var isHovered = false
    @State private var previewRect = CGRect.zero
    private nonisolated static let space = "store-tile"

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.storeTilePadding) {
            preview
                .spotShown(drag.carry?.id != card.id)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.space)) }) { previewRect = $0 }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(height: SpotTokens.storePreviewHeight)
                .contentShape(Rectangle())
                .gesture(DragGesture(coordinateSpace: .named(Self.space))
                    .onChanged { value in if let point = StoreDrag.pointer { drag.move(card, to: point, grab: grab(at: value.startLocation)) } }
                    .onEnded { _ in drag.drop(store) })
            HStack(spacing: SpotTokens.wordsGap) {
                SettingsSpotIcon(spot: card.spot, side: SpotTokens.settingsRowTile)
                VStack(alignment: .leading, spacing: SpotType.lineGap) {
                    Text(card.spot.name)
                        .font(SpotType.title)
                        .lineLimit(1)
                    Text(card.spot.subtitle ?? "")
                        .font(SpotType.detail)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .frame(height: 2 * SpotType.detailLine, alignment: .topLeading)
                }
                Spacer(minLength: 0)
                if model == nil || card.mark != nil {
                    action
                }
            }
        }
        .padding(SpotTokens.storeTilePadding)
        .background(SpotTheme.ink.opacity(isHovered ? SpotTheme.fill : SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
        .onHover { isHovered = $0 }
        .contentShape(Rectangle())
        .onTapGesture { open() }
        .accessibilityAddTraits(.isButton)
        .coordinateSpace(name: Self.space)
    }

    private func open() {
        if let model {
            model.openStorePage(card.id)
        } else {
            Task { await store.open(card.id) }
        }
    }

    private var action: some View {
        Group {
            if card.mark == nil {
                Button("Install") { Task { await store.open(card.id, isModal: true) } }
            } else {
                Label("Installed", systemImage: "checkmark")
                    .font(SpotType.detail)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minWidth: SpotTokens.storeActionWidth, alignment: .trailing)
    }

    private func grab(at start: CGPoint) -> CGPoint {
        guard previewRect.width > 0, previewRect.height > 0 else { return StoreCarry.centre }
        return CGPoint(x: (start.x - previewRect.minX) / previewRect.width, y: (start.y - previewRect.minY) / previewRect.height)
    }

    @ViewBuilder
    private var preview: some View {
        if card.samples.drawsCard {
            StoreCardPreview(spot: card.spot, face: card.samples.face, size: card.samples.size)
        } else {
            SettingsSpotIcon(spot: card.spot, side: SpotTokens.storePreviewIcon)
        }
    }
}
