import OpenspotCore
import SwiftUI

struct SpotArrangeFoot: View {
    let model: SpotsModel

    var body: some View {
        HStack(spacing: SpotTokens.columnGap) {
            ArrangeFootButton(title: "Pack", symbol: "square.grid.2x2") { model.packPanel() }
            ArrangeFootButton(title: "Undo", symbol: "arrow.uturn.backward") { model.undoArrange() }
                .disabled(!model.canUndoArrange)
        }
    }
}

private struct ArrangeFootButton: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(SpotType.strong)
                .foregroundStyle(SpotTheme.glassInk)
                .opacity(isEnabled ? 1 : SpotTheme.disabledStrength)
                .padding(.horizontal, SpotTokens.arrangeButtonPadding)
                .frame(height: SpotTokens.arrangeButton)
                .spotGlass(in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
