import OpenspotCore
import SwiftUI

struct LookSpotTile: View {
    let entry: SpotsModel.Entry
    let name: String
    let model: SpotsModel
    let isOwn: Bool

    var body: some View {
        let card = CGSize(width: SpotTokens.width(columns: SpotSize.wide.columns), height: SpotTokens.height(rows: SpotSize.wide.rows))
        GeometryReader { space in
                SpotCardView(entry: entry, size: .wide, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
                    .environment(\.spotWearsSkin, true)
                    .environment(\.spotIsShown, true)
                    .frame(width: card.width, height: card.height)
                    .allowsHitTesting(false)
                    .scaleEffect(min(1, space.size.width / card.width))
                    .frame(width: space.size.width, height: space.size.height)
            }
            .aspectRatio(card.width / card.height, contentMode: .fit)
            .contentShape(Rectangle())
        .onTapGesture { model.pickLook(entry.id) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isOwn ? "\(name), its own look" : name)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default) { model.pickLook(entry.id) }
        .help("Style \(name)")
    }
}
