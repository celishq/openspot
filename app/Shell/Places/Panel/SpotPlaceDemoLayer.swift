import OpenspotCore
import SwiftUI

struct SpotPlaceDemoLayer: View {
    let model: SpotsModel

    static let unselectable = Int.min

    var body: some View {
        if let demo = model.placeDemo {
            let origin = SpotTokens.panelOrigin()
            ZStack(alignment: .topLeading) {
                Text(demo.query)
                    .font(SpotType.input)
                    .foregroundStyle(demo.isPlaceholder ? SpotTheme.glassSecondary : SpotTheme.glassInk)
                    .lineLimit(1)
                    .frame(height: SpotTokens.cell)
                    .offset(x: SpotFieldView.panelTextLeft, y: SpotTokens.halo)
                if let chip = demo.chip {
                    SpotAttachmentCard(icon: chip)
                        .frame(width: SpotTokens.attachmentStack(count: AttachmentStack.pile), height: SpotTokens.cell, alignment: .trailing)
                        .offset(x: SpotFieldView.attachmentLeft, y: SpotTokens.halo)
                }
                ForEach(Array(zip(demo.rows, demo.placements)), id: \.0.id) { entry, placement in
                    let rect = placement.rect.offsetBy(dx: origin.x, dy: origin.y)
                    SpotCardView(entry: entry, size: placement.size, index: SpotPlaceDemoLayer.unselectable, isPressed: false, takesDrag: false, isDropTarget: false, model: model, isInSearch: !demo.query.isEmpty)
                        .offset(x: rect.minX, y: rect.minY)
                }
            }
            .allowsHitTesting(false)
            .transition(.opacity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(demo.query.isEmpty ? "The search field" : "A search for \(demo.query): \(demo.rows.map { $0.item?.title ?? $0.spot.name }.joined(separator: ", "))")
        }
    }
}
