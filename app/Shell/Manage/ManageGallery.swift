import OpenspotCore
import SwiftUI

struct ManageGallery: View {
    let model: SpotsModel
    let origin: CGPoint

    var body: some View {
        let manage = model.manage
        VStack(spacing: 0) {
            if let item = manage.pickedItem {
                ManageItemStage(model: model, item: item, origin: origin, limit: SpotTokens.manageGalleryScale)
                    .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
                    .padding(SpotTokens.manageTileGap)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(manage.place == .store ? "Loading the store…" : "No spots here")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            ScrollView(.horizontal) {
                LazyHStack(spacing: SpotTokens.manageTileGap) {
                    ForEach(manage.items) { item in
                        thumb(item, isPicked: manage.chosen.contains(item.id))
                    }
                }
                .padding(SpotTokens.manageTileGap)
            }
            .frame(height: SpotTokens.manageGalleryStrip)
        }
    }

    private func thumb(_ item: ManageItem, isPicked: Bool) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.manageRowRadius)
        return ManageItemStage(model: model, item: item, origin: origin)
            .frame(width: SpotTokens.manageGalleryThumb)
            .background(SpotTheme.manageTileFace, in: shape)
            .clipShape(shape)
            .overlay(shape.strokeBorder(isPicked ? SpotTheme.settingsSelection : SpotTheme.ink.opacity(SpotTheme.settingsRim).color, lineWidth: isPicked ? SpotTokens.manageTileRing : SpotTokens.settingsRim))
            .contentShape(shape)
            .onTapGesture { ManageRow.click(item.id, in: model) }
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item, origin] rect in
                model.manage.keep(row: item.id, at: rect.offsetBy(dx: -origin.x, dy: -origin.y))
            }
            .onDisappear { [model, item] in model.manage.keep(row: item.id, at: nil) }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(item.title)
    }
}
