import OpenspotCore
import SwiftUI

struct LookMaterialChoice: View {
    let skin: Skin
    let entry: SpotsModel.Entry
    let size: SpotSize
    let model: SpotsModel
    let isOwn: Bool
    let isChosen: Bool
    let sweep: Int
    let choose: () -> Void

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageLookRailCorner)
        VStack(alignment: .leading, spacing: SpotTokens.pageLookWords) {
            Text(skin.material.lookTitle)
                .font(SpotType.pageToolbarTitle)
                .foregroundStyle(isChosen ? Color.accentColor : .primary)
            LookMaterialCard(skin: skin, entry: entry, size: size, model: model, isOwn: isOwn, sweep: sweep)
                .overlay { shape.stroke(isChosen ? Color.accentColor : .clear, lineWidth: SpotTokens.pageLookRing) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture(perform: choose)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(skin.material.lookTitle)
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, choose)
    }
}
