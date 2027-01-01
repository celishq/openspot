import OpenspotCore
import SwiftUI

struct RowCheck: View {
    let isOn: Bool

    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(SpotType.body.weight(.regular))
            .imageScale(.large)
            .symbolRenderingMode(.palette)
            .foregroundStyle(isOn ? AnyShapeStyle(SpotTheme.onAccent) : SpotTheme.glassSecondary, SpotTheme.accent)
            .frame(width: SpotTokens.rowCheck)
            .accessibilityLabel(isOn ? "Selected" : "Not selected")
    }
}
