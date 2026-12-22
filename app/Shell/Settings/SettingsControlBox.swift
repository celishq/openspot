import OpenspotCore
import SwiftUI

struct SettingsControlBox: ViewModifier {
    let isActive: Bool
    var isClash = false

    func body(content: Content) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageRecordCorner)
        let rim: Color = isActive ? .accentColor : isClash ? SpotTheme.settingsClash : Color.primary.opacity(SpotTheme.settingsCapRim)
        content
            .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
            .overlay(shape.strokeBorder(rim, lineWidth: isActive ? SpotTokens.pageRecordRing : SpotTokens.pageRim).allowsHitTesting(false))
            .contentShape(shape)
    }
}
