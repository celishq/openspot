import OpenspotCore
import SwiftUI

struct ManageHideDrop: View {
    let manage: ManageBook
    let size: CGSize

    var body: some View {
        let isShown = manage.hidesOnDrop
        let area = manage.dropArea(in: size)
        ZStack {
            if isShown {
                SpotRoundShape(SurfaceEdge.window.inner(by: SpotTokens.manageRowPadding))
                    .fill(.regularMaterial)
                    .overlay { ManageHideCapsule(isOver: manage.isOverDrop) }
                    .transition(.opacity)
            }
        }
        .frame(width: area.width, height: area.height)
        .offset(x: area.minX, y: area.minY)
        .animation(SpotMotion.fade(isShown: isShown), value: isShown)
        .allowsHitTesting(false)
    }
}
