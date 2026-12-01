import OpenspotCore
import SwiftUI

struct SignedReleaseRow: View {
    let release: SignedRelease

    var body: some View {
        let side = SpotTokens.chopReleaseSide
        HStack(alignment: .top, spacing: SpotTokens.chopRowGap) {
            ChopFace(key: release.author.account, chop: release.author.chop, side: side, showsSeal: false, tilts: false)
                .frame(width: side, height: side)
            VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                HStack(spacing: SpotTokens.storeMarkPadding) {
                    Text(release.author.name).font(SpotType.title).lineLimit(1)
                    if release.isOwner { OwnerMark() }
                }
                Group {
                    Text(release.line)
                    if let note = release.note { Text(note) }
                    if release.showsAccount {
                        Text("Account \(release.author.account)").textSelection(.enabled)
                    }
                }
                .font(SpotType.settingsPageLine)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}
