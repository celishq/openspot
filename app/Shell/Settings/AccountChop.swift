import OpenspotCore
import SwiftUI

struct AccountChop: View {
    let account: AccountStatus
    let chop: Chop
    let copy: () -> Void
    @State private var showsKey = false

    var body: some View {
        let card = PublisherCard.size
        VStack(spacing: SpotTokens.accountChopGap) {
            stamp
            VStack(spacing: SpotTokens.settingsTitleGap) {
                if let handle = account.handle {
                    Text("@\(handle)").font(SpotType.accountHandle).lineLimit(1).minimumScaleFactor(SpotType.leastValueScale)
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
            }
        }
        .frame(width: card.width + 2 * SpotTokens.publisherTiltReach.width)
    }

    private var stamp: some View {
        let key = account.npub ?? ""
        let side = SpotTokens.accountChopSide
        let room = side * SpotTokens.chopTileEmblem
        return ChopFlip(
            turn: showsKey ? 1 : 0, radius: side * SpotTokens.chopTileRadius / SpotTokens.chopTile,
            front: PublisherChop(key: key, chop: chop, side: side, showsSeal: false),
            back: CardEmblem(dots: KeyLook(key: key).emblem).fill(SpotTheme.chopSealDot).frame(width: room, height: room)
        )
        .frame(width: side, height: side)
        .overlay(alignment: .bottomTrailing) { ChopMark(key: key, chop: chop, side: side, showsKey: showsKey) }
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(SpotMotion.move) { showsKey.toggle() } }
        .accessibilityAddTraits(.isButton)
        .help(showsKey ? "The mark made from your key. Click to see your own chop." : "Your own chop. Click to see the mark made from your key.")
    }
}
