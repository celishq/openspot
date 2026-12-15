import OpenspotCore
import SwiftUI

struct HubHideDrop: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        let isOver = model.isOverHideDrop
        HubCover(shown: model.hub.session.showsHideDrop ? true : nil, area: model.hub.dropArea(in: size), isLit: isOver) { _ in
            Label("Drop to Hide", systemImage: "eye.slash")
                .font(SpotType.pageToolbarTitle)
                .foregroundStyle(isOver ? SpotTheme.onAccent.color : .primary)
                .scaleEffect(isOver ? MotionTokens.focusedScale : 1)
                .animation(SpotMotion.press, value: isOver)
        }
    }
}
