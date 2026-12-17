import OpenspotCore
import SwiftUI

struct LookPickBar: View {
    let picking: LookPicking

    var body: some View {
        if picking.isChoosing {
            bar
        }
    }

    private var bar: some View {
        let picked = picking.picked
        return HStack(spacing: SpotTokens.pageRowGap) {
            AsyncImage(url: picked) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.primary.opacity(SpotTheme.settingsQuietFill)
            }
            .frame(width: SpotTokens.pageLookBadge, height: SpotTokens.pageLookBadge)
            .clipShape(SpotRoundShape(radius: SpotTokens.pageLookThumbCorner))
            VStack(alignment: .leading, spacing: SpotTokens.pageHeroLine) {
                Text(picked == nil || picked == picking.before ? "Choose a picture" : picked?.deletingPathExtension().lastPathComponent ?? "")
                    .font(SpotType.pageHero)
                    .lineLimit(1)
                Text(picked == nil || picked == picking.before ? "Pick one below, or drop a file here." : "Ready to apply.")
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            Button("Cancel") { picking.cancel() }
                .buttonStyle(.bordered)
            Button("Use picture") {
                picking.use()
                picking.end()
            }
                .buttonStyle(.borderedProminent)
                .disabled(picked == nil || picked == picking.before)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .frame(minHeight: SpotTokens.pageLookBadge)
    }
}
