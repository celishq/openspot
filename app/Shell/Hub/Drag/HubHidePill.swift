import OpenspotCore
import SwiftUI

struct HubHidePill: View {
    let isOver: Bool

    var body: some View {
        ZStack {
            label.foregroundStyle(.primary).spotShown(!isOver)
            label.foregroundStyle(SpotTheme.onAccent.color).spotShown(isOver).accessibilityHidden(true)
        }
        .padding(.horizontal, SpotTokens.hubHidePillInset)
        .frame(height: SpotTokens.hubHidePill)
        .spotGlass(isOver ? .regular.tint(SpotTheme.settingsSelection) : .regular, in: Capsule())
        .scaleEffect(isOver ? MotionTokens.targetScale : 1)
        .animation(SpotMotion.press, value: isOver)
    }

    private var label: some View {
        Label("Hide", systemImage: "eye.slash")
            .font(SpotType.pageToolbarTitle)
    }
}
