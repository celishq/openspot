import OpenspotCore
import SwiftUI

struct ManageHideDrop: View {
    let manage: ManageBook
    let size: CGSize

    var body: some View {
        if manage.hidesOnDrop {
            let area = manage.dropArea(in: size)
            let shape = SpotRoundShape(SurfaceEdge.window.inner(by: SpotTokens.manageRowPadding))
            let isOver = manage.isOverDrop
            ZStack {
                shape.fill(SpotTheme.settingsSelection.opacity(isOver ? SpotTheme.manageDropTintOver : SpotTheme.manageDropTint))
                shape.strokeBorder(SpotTheme.settingsSelection, style: StrokeStyle(lineWidth: SpotTokens.ring, dash: SpotTokens.settingsLookDash))
                VStack(spacing: SpotTokens.manageRowPadding) {
                    Image(systemName: "eye.slash")
                        .font(SpotType.settingsEmptySymbol)
                    Text("Drop here to hide")
                        .font(SpotType.settingsPageTitle)
                }
                .foregroundStyle(SpotTheme.settingsSelection)
            }
            .frame(width: area.width, height: area.height)
            .offset(x: area.minX, y: area.minY)
            .allowsHitTesting(false)
        }
    }
}
