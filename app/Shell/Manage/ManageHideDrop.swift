import OpenspotCore
import SwiftUI

struct ManageHideDrop: View {
    let manage: ManageBook

    var body: some View {
        if manage.hidesOnDrop {
            let shape = SpotRoundShape(radius: SpotTokens.manageRowRadius)
            ZStack {
                shape.fill(SpotTheme.settingsSelection.opacity(SpotTheme.manageDropTint))
                shape.strokeBorder(SpotTheme.settingsSelection, style: StrokeStyle(lineWidth: SpotTokens.ring, dash: SpotTokens.settingsLookDash))
                Text("Drop here to hide")
                    .font(SpotType.settingsPageTitle)
                    .foregroundStyle(SpotTheme.onAccent)
                    .padding(.horizontal, SpotTokens.manageRowPadding * 2)
                    .padding(.vertical, SpotTokens.manageRowPadding)
                    .background(SpotTheme.settingsSelection, in: Capsule())
            }
            .padding(SpotTokens.manageRowPadding)
            .allowsHitTesting(false)
        }
    }
}
