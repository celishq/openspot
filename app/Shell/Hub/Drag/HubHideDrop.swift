import OpenspotCore
import SwiftUI

struct HubHideDrop: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        let area = model.hub.pane.dropArea(in: size)
        ZStack(alignment: .bottom) {
            if model.hub.session.showsHideDrop {
                HubHidePill(isOver: model.isOverHideDrop)
                    .padding(.bottom, SpotTokens.hubHidePillFoot)
                    .transition(.opacity)
            }
        }
        .frame(width: area.width, height: area.height, alignment: .bottom)
        .offset(x: area.minX, y: area.minY)
        .allowsHitTesting(false)
    }
}
