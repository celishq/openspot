import OpenspotCore
import SwiftUI

struct AccountChop: View {
    let account: AccountStatus?
    let author: Author?
    let name: () -> Void
    let claim: () -> Void
    @State private var showsKey = false

    var body: some View {
        VStack(spacing: SpotTokens.accountChopGap) {
            if let key = account?.id {
                stamp(key)
            } else {
                SettingsAvatar(side: SpotTokens.accountChopSide)
            }
            if let account, account.signedIn {
                VStack(spacing: SpotTokens.settingsTitleGap) {
                    if account.handle != nil, let author {
                        heading(author.name)
                        mark(account, author)
                    } else {
                        Button("Add Handle…", action: name).buttonStyle(.link).font(SpotType.accountKey)
                    }
                }
            }
        }
        .frame(width: SpotTokens.accountChopWidth)
    }

    @ViewBuilder
    private func mark(_ account: AccountStatus, _ author: Author) -> some View {
        if let mark = author.confirmedMark {
            Text(mark).font(SpotType.accountKey).foregroundStyle(SpotTheme.settingsDone)
        } else if account.claimed == false {
            HStack(spacing: SpotTokens.settingsUseGap) {
                Text("Not claimed yet").foregroundStyle(SpotTheme.settingsLate)
                Button("Try Now", action: claim).buttonStyle(.link)
            }
            .font(SpotType.accountKey)
            .help("Openspot claims your handle again each time it starts.")
        }
    }

    private func heading(_ words: String) -> some View {
        Text(words).font(SpotType.accountHandle).lineLimit(1).minimumScaleFactor(SpotType.leastValueScale)
    }

    private func stamp(_ key: String) -> some View {
        let chop = author?.chop ?? .plain
        let side = SpotTokens.accountChopSide
        return ChopFlip(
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
    }
}
