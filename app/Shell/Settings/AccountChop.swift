import OpenspotCore
import SwiftUI

struct AccountChop: View {
    let account: AccountStatus
    let chop: Chop
    let copy: () -> Void

    var body: some View {
        let card = PublisherCard.size
        VStack(spacing: SpotTokens.accountChopGap) {
            PublisherChop(key: account.npub ?? "", chop: chop, side: SpotTokens.accountChopSide)
            VStack(spacing: SpotTokens.settingsTitleGap) {
                if let handle = account.handle {
                    Text("@\(handle)").font(SpotType.settingsTitle).lineLimit(1).minimumScaleFactor(SpotType.leastValueScale)
                }
                Button(action: copy) {
                    HStack(spacing: SpotTokens.publisherPillGap) {
                        Text(account.shortNpub ?? "").monospaced()
                        Image(systemName: "doc.on.doc")
                        if let since = account.since { Text("· Since \(since)") }
                    }
                    .font(SpotType.detail)
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Copy your whole key")
            }
        }
        .frame(width: card.width + 2 * SpotTokens.publisherTiltReach.width, height: card.height + 2 * SpotTokens.publisherTiltReach.height)
    }
}
