import OpenspotCore
import SwiftUI

struct AccountCard<Name: View, Lines: View, Actions: View>: View {
    let key: String?
    var chop = Chop.plain
    var isFocused = false
    @ViewBuilder let name: () -> Name
    @ViewBuilder let lines: () -> Lines
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.settingsGrantCorner)
        VStack(spacing: SpotTokens.accountChopGap) {
            if let key {
                ChopTile(key: key, chop: chop, side: SpotTokens.accountChopSide, isOwn: true)
            } else {
                SettingsAvatar(side: SpotTokens.accountChopSide)
            }
            VStack(spacing: SpotTokens.settingsTitleGap) {
                name()
                    .font(SpotType.settingsHero)
                lines()
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(SpotTokens.settingsSheetPadding)
        .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
        .overlay { shape.strokeBorder(isFocused ? SpotTheme.accent : .clear, lineWidth: SpotTokens.settingsSwitchRing) }
        .overlay(alignment: .topTrailing) {
            actions().padding(SpotTokens.settingsValueGap)
        }
    }
}
