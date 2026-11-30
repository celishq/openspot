import OpenspotCore
import SwiftUI

struct AccountChop: View {
    let account: AccountStatus?
    let chop: Chop
    let name: () -> Void
    let copy: () -> Void
    @State private var showsKey = false

    var body: some View {
        VStack(spacing: SpotTokens.accountChopGap) {
            if let key = account?.npub {
                stamp(key)
            } else {
                SettingsAvatar(side: SpotTokens.accountChopSide)
            }
            VStack(spacing: SpotTokens.settingsTitleGap) {
                if let account, account.signedIn {
                    if let handle = account.handle {
                        heading("@\(handle)")
                    } else {
                        Button("Add Handle…", action: name).buttonStyle(.link).font(SpotType.accountKey)
                    }
                    Button(action: copy) {
                        HStack(spacing: SpotTokens.publisherPillGap) {
                            ChopKeyText(short: account.shortNpub ?? "", ink: AnyShapeStyle(.primary), font: SpotType.accountKey)
                            Image(systemName: "doc.on.doc").font(SpotType.title).foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Copy your whole key")
                } else {
                    heading("Sign In to Publish")
                    Text("No key on this Mac yet").font(SpotType.accountKey).foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: SpotTokens.accountChopWidth)
    }

    private func heading(_ words: String) -> some View {
        Text(words).font(SpotType.accountHandle).lineLimit(1).minimumScaleFactor(SpotType.leastValueScale)
    }

    private func stamp(_ key: String) -> some View {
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
