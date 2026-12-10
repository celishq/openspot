import OpenspotCore
import SwiftUI

struct LibraryHideCapsule: View {
    let isOver: Bool

    var body: some View {
        Label("Drop to Hide", systemImage: "eye.slash")
            .font(SpotType.settingsPageTitle)
            .foregroundStyle(isOver ? SpotTheme.onAccent.color : .primary)
            .padding(.horizontal, SpotTokens.pageMargin)
            .padding(.vertical, SpotTokens.libraryRowPadding)
            .background(isOver ? SpotTheme.settingsSelection : .clear, in: Capsule())
            .spotGlass(in: Capsule())
            .scaleEffect(isOver ? MotionTokens.focusedScale : 1)
            .animation(SpotMotion.press, value: isOver)
    }
}
