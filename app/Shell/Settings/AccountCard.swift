import OpenspotCore
import SwiftUI

struct AccountCard<Name: View, Lines: View, Actions: View>: View {
    let key: String?
    var chop = Chop.plain
    var draft: ChopDraft?
    var edition = 0
    var moves = false
    var isFocused = false
    @ViewBuilder let name: () -> Name
    @ViewBuilder let lines: () -> Lines
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.accountCardCorner)
        VStack(spacing: SpotTokens.accountChopGap) {
            if let key {
                ChopTile(key: key, chop: draft?.chop ?? chop, side: SpotTokens.accountChopSide, isOwn: true)
                    .environment(\.spotMoves, moves)
                    .id(edition)
            } else {
                SettingsAvatar(side: SpotTokens.accountChopSide)
            }
            VStack(spacing: SpotTokens.pageTitleGap) {
                name()
                    .font(SpotType.pageHero)
                lines()
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(SpotTokens.pageSheetPadding)
        .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
        .overlay { shape.strokeBorder(isFocused ? Color.accentColor : .clear, lineWidth: SpotTokens.accountCardRing) }
        .overlay(alignment: .topTrailing) {
            actions().padding(SpotTokens.pageValueGap)
        }
    }
}
