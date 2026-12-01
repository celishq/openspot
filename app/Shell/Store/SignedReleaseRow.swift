import OpenspotCore
import SwiftUI

struct SignedReleaseRow: View {
    enum Link {
        case none, solid, broken
    }

    let release: SignedRelease
    let above: Link
    let below: Link
    let showsKey: Bool
    let flip: () -> Void

    var body: some View {
        let side = SpotTokens.chopReleaseSide
        HStack(alignment: .top, spacing: SpotTokens.chopRowGap) {
            VStack(spacing: 0) {
                line(above).frame(height: SpotTokens.chopTimelinePad)
                ChopFlip(
                    turn: showsKey ? 1 : 0, radius: SpotTokens.chopRadius(side: side),
                    front: ChopFace(key: release.author.account, chop: release.author.chop, side: side, showsSeal: false, tilts: false).frame(width: side, height: side),
                    back: ChopKeyEmblem(key: release.author.account, side: side).frame(width: side, height: side)
                )
                .frame(width: side, height: side)
                .contentShape(Rectangle())
                .onTapGesture(perform: flip)
                .accessibilityAddTraits(.isButton)
                .help("Account \(release.author.account)")
                line(below).frame(maxHeight: .infinity)
            }
            .frame(width: side)
            VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                HStack(alignment: .firstTextBaseline, spacing: SpotTokens.storeMarkPadding) {
                    Text(release.author.name).font(SpotType.title).lineLimit(1)
                    if release.isOwner { OwnerMark() }
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    Text(release.line)
                        .font(SpotType.settingsPageLine)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let note = release.note {
                    Text(note)
                        .font(SpotType.settingsPageLine)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, SpotTokens.chopTimelinePad)
            .frame(minHeight: side + SpotTokens.chopTimelinePad * 2, alignment: .center)
        }
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Copy Account ID") { try? SpotClipboard().copy(text: release.author.account) }
        }
    }

    @ViewBuilder
    private func line(_ link: Link) -> some View {
        switch link {
        case .none: Color.clear
        case .solid: Rectangle().fill(SpotTheme.ink.opacity(SpotTheme.track)).frame(width: SpotTokens.dividerHeight)
        case .broken:
            Stem()
            .stroke(SpotTheme.ink.opacity(SpotTheme.track), style: StrokeStyle(lineWidth: SpotTokens.dividerHeight, dash: [SpotTokens.chopTimelineDash]))
            .frame(width: SpotTokens.dividerHeight)
        }
    }
}

private struct Stem: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}
