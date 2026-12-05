import OpenspotCore
import SwiftUI

struct AccountCard<Lines: View, Actions: View>: View {
    let key: String?
    var chop = Chop.plain
    let handle: String
    var isDraft = false
    var width: CGFloat? = SpotTokens.accountCardWidth
    @ViewBuilder let lines: () -> Lines
    @ViewBuilder let actions: () -> Actions
    @State private var showsKey = false

    var body: some View {
        VStack(spacing: SpotTokens.accountChopGap) {
            face
            VStack(spacing: SpotTokens.settingsTitleGap) {
                Text("@\(handle)")
                    .font(SpotType.settingsHero)
                    .foregroundStyle(isDraft ? .secondary : .primary)
                    .lineLimit(1)
                    .minimumScaleFactor(SpotType.leastValueScale)
                lines()
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(SpotTokens.settingsSheetPadding)
        .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.settingsGrantCorner))
        .overlay(alignment: .topTrailing) {
            actions().padding(SpotTokens.settingsValueGap)
        }
        .frame(width: width)
    }

    @ViewBuilder
    private var face: some View {
        let side = SpotTokens.accountChopSide
        if let key {
            let chop = chop
            ChopFlip(
                turn: showsKey ? 1 : 0, radius: SpotTokens.chopRadius(side: side),
                front: ChopFace(key: key, chop: chop, side: side, showsSeal: false),
                back: ChopKeyEmblem(key: key, side: side)
            )
            .frame(width: side, height: side)
            .overlay(alignment: .bottomTrailing) { ChopMark(key: key, chop: chop, side: side, showsKey: showsKey) }
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(SpotMotion.move) { showsKey.toggle() } }
            .accessibilityAddTraits(.isButton)
            .help(showsKey ? "The mark made from your key. Click to see your own chop." : "Your own chop. Click to see the mark made from your key.")
        } else {
            SettingsAvatar(side: side)
        }
    }
}
