import OpenspotCore
import SwiftUI

struct SpotAttachmentCard: View, Equatable {
    let look: AttachmentChip.Look
    var badge: AttachmentValue.Kind.Badge? = nil
    var isQuiet = false
    var scale: CGFloat = 1

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.attachmentCardRadius)
        ZStack {
            picture
                .id(look)
                .transition(.opacity)
        }
        .frame(width: SpotTokens.attachmentCard, height: SpotTokens.attachmentCard)
        .background {
            shape.fill(SpotTheme.attachmentFace)
                .shadow(color: SpotTheme.attachmentFarShadow.color, radius: SpotTokens.attachmentFarShadowRadius, y: SpotTokens.attachmentFarShadowDrop)
                .shadow(color: SpotTheme.attachmentNearShadow.color, radius: SpotTokens.attachmentNearShadowRadius, y: SpotTokens.attachmentNearShadowDrop)
                .opacity(isQuiet ? MotionTokens.hiddenOpacity : 1)
        }
        .overlay(SpotRoundShape(radius: SpotTokens.attachmentCardRadius + SpotTokens.attachmentBorder / scale).strokeBorder(SpotTheme.attachmentRim, lineWidth: SpotTokens.attachmentBorder / scale).padding(-SpotTokens.attachmentBorder / scale).opacity(isQuiet ? MotionTokens.hiddenOpacity : 1))
        .overlay(alignment: .bottomTrailing) { kindMark }
    }

    @ViewBuilder
    private var picture: some View {
        switch look {
        case .file(.file(let path)):
            SpotNativeIcon(path: path, size: SpotTokens.attachmentIcon / IconBody.share)
                .frame(width: SpotTokens.attachmentIcon, height: SpotTokens.attachmentIcon)
                .clipShape(SpotRoundShape(radius: SpotTokens.attachmentIconRadius))
                .grayscale(isQuiet ? 1 : 0)
                .opacity(isQuiet ? SpotTheme.attachmentQuietPicture : 1)
        case .file(let file):
            SpotItemIcon(icon: file, glyph: nil, symbol: nil, size: SpotTokens.attachmentIcon / IconBody.share)
                .frame(width: SpotTokens.attachmentIcon, height: SpotTokens.attachmentIcon)
                .clipShape(SpotRoundShape(radius: SpotTokens.attachmentIconRadius))
                .grayscale(isQuiet ? 1 : 0)
                .opacity(isQuiet ? SpotTheme.attachmentQuietPicture : 1)
        case .glyph(let glyph):
            Text(verbatim: glyph)
                .font(SpotType.itemGlyph(side: SpotTokens.attachmentIcon))
                .frame(width: SpotTokens.attachmentIcon, height: SpotTokens.attachmentIcon)
                .grayscale(isQuiet ? 1 : 0)
                .opacity(isQuiet ? SpotTheme.attachmentQuietPicture : 1)
        case .color(let hex):
            SpotItemIcon(color: hex, size: SpotTokens.attachmentIcon)
                .grayscale(isQuiet ? 1 : 0)
                .opacity(isQuiet ? SpotTheme.attachmentQuietPicture : 1)
        case .symbol(let symbol):
            let tile = SpotRoundShape(radius: SpotTokens.attachmentIconRadius)
            ZStack {
                tile.fill(LinearGradient(colors: [SpotTheme.attachmentTileTop.color, SpotTheme.attachmentTileBottom.color], startPoint: .top, endPoint: .bottom))
                    .overlay(Image(systemName: symbol).font(SpotType.attachmentTile).foregroundStyle(SpotTheme.attachmentTileInk))
                    .opacity(isQuiet ? MotionTokens.hiddenOpacity : 1)
                tile.fill(SpotTheme.attachmentQuietFill)
                    .overlay(Image(systemName: symbol).font(SpotType.attachmentTile).modifier(SpotSecondaryText()))
                    .opacity(isQuiet ? 1 : MotionTokens.hiddenOpacity)
            }
            .frame(width: SpotTokens.attachmentIcon, height: SpotTokens.attachmentIcon)
        }
    }

    @ViewBuilder
    private var kindMark: some View {
        if let badge {
            let leaf = SpotLeafShape(radius: SpotTokens.attachmentIconRadius)
            glyph(of: badge)
                .font(SpotType.attachmentBadge)
                .modifier(SpotSecondaryText())
                .offset(x: SpotTokens.attachmentBadgeNudge, y: SpotTokens.attachmentBadgeNudge)
                .frame(width: SpotTokens.attachmentBadge, height: SpotTokens.attachmentBadge)
                .background(leaf.fill(SpotTheme.attachmentBadgeFace))
                .overlay(alignment: .topLeading) { SpotLeafShape(radius: SpotTokens.attachmentIconRadius, isSeam: true).stroke(SpotTheme.attachmentRim, lineWidth: SpotTokens.attachmentBorder) }
                .padding(SpotTokens.attachmentInset)
                .transition(.opacity)
        }
    }

    @ViewBuilder
    private func glyph(of badge: AttachmentValue.Kind.Badge) -> some View {
        switch badge {
        case .symbol(let symbol): Image(systemName: symbol)
        case .letter(let letter): Text(verbatim: letter)
        }
    }
}
