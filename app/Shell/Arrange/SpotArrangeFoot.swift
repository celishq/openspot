import OpenspotCore
import SwiftUI

struct SpotArrangeFoot: View {
    let model: SpotsModel

    var body: some View {
        Button { model.packPanel() } label: {
            Label("Pack", systemImage: "square.grid.2x2")
                .font(SpotType.detail)
                .foregroundStyle(SpotTheme.glassInk)
                .padding(.horizontal, SpotTokens.hintEndPadding)
                .frame(height: SpotTokens.hintPillHeight)
                .spotGlass(in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .center)
    }
}
