import OpenspotCore
import SwiftUI

struct SignedRunLine: View {
    let run: SignedRun
    let showsKey: Bool
    let flip: () -> Void

    var body: some View {
        HStack(spacing: SpotTokens.chopRowGap) {
            chop
            VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                HStack(spacing: SpotTokens.storeMarkPadding) {
                    Text(run.author.name).font(SpotType.title).lineLimit(1)
                    if run.isOwner { OwnerMark() }
                }
                if let key = run.author.shortKey {
                    Text(key)
                        .font(SpotType.pageLead)
                        .monospaced()
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(run.line)
                    .font(SpotType.pageLead)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var chop: some View {
        let author = run.author
        return ChopTurn(key: author.account, chop: author.chop, side: SpotTokens.chopTile, showsKey: showsKey, showsMark: true)
        .shadow(color: SpotTheme.chopShadow, radius: SpotTokens.chopMarkShadow, y: SpotTokens.chopMarkShadowDrop)
        .contentShape(Rectangle())
        .onTapGesture(perform: flip)
        .accessibilityAddTraits(.isButton)
        .help(author.name)
    }
}
