import OpenspotCore
import SwiftUI

struct SpotAttachmentCard: View, Equatable {
    let icon: Icon
    var badge: Thing.Kind.Badge? = nil
    var isQuiet = false
    var isLoading = false
    var scale: CGFloat = 1

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.attachmentCardRadius)
        ZStack {
            picture
                .modifier(SpotPulse(isActive: isLoading))
                .id(icon.pictureID)
                .transition(.opacity)
        }
        .frame(width: SpotTokens.attachmentCard, height: SpotTokens.attachmentCard)
        .background {
            shape.fill(SpotTheme.attachmentFace)
                .shadow(color: SpotTheme.attachmentFarShadow.color, radius: SpotTokens.attachmentFarShadowRadius, y: SpotTokens.attachmentFarShadowDrop)
                .shadow(color: SpotTheme.attachmentNearShadow.color, radius: SpotTokens.attachmentNearShadowRadius, y: SpotTokens.attachmentNearShadowDrop)
                .spotShown(!isQuiet && icon.logo == nil)
        }
        .overlay(SpotRoundShape(radius: SpotTokens.attachmentCardRadius + SpotTokens.attachmentBorder / scale).strokeBorder(SpotTheme.attachmentRim, lineWidth: SpotTokens.attachmentBorder / scale).padding(-SpotTokens.attachmentBorder / scale).spotShown(!isQuiet && icon.logo == nil))
        .overlay(alignment: .bottomTrailing) { kindMark }
    }

    @ViewBuilder
    private var picture: some View {
        if let symbol = icon.symbol {
            tile(symbol)
        } else {
            face
                .grayscale(isQuiet ? 1 : 0)
                .opacity(isQuiet ? SpotTheme.attachmentQuietPicture : 1)
        }
    }

    @ViewBuilder
    private var face: some View {
        let side = SpotTokens.attachmentIcon
        switch icon {
        case .logo(let logo): LogoTile(logo: logo, side: SpotTokens.attachmentCard)
        case .color: SpotItemIcon(icon: icon, size: side)
        case .glyph(let glyph):
            Text(verbatim: glyph)
                .font(SpotType.itemGlyph(side: side))
                .frame(width: side, height: side)
        default:
            fileFace
                .frame(width: side, height: side)
                .clipShape(SpotRoundShape(radius: SpotTokens.attachmentIconRadius))
        }
    }

    @ViewBuilder
    private var fileFace: some View {
        let size = SpotTokens.attachmentIcon / IconBody.share
        if case .file(let path)? = icon.fileIcon {
            SpotNativeIcon(path: path, size: size)
        } else {
            SpotItemIcon(icon: icon, size: size)
        }
    }

    private func tile(_ symbol: String) -> some View {
        let tile = SpotRoundShape(radius: SpotTokens.attachmentIconRadius)
        return ZStack {
            tile.fill(LinearGradient(colors: [SpotTheme.attachmentTileTop.color, SpotTheme.attachmentTileBottom.color], startPoint: .top, endPoint: .bottom))
                .overlay(Image(systemName: symbol).font(SpotType.attachmentTile).foregroundStyle(SpotTheme.attachmentTileInk))
                .spotShown(!isQuiet)
            tile.fill(SpotTheme.attachmentQuietFill)
                .overlay(Image(systemName: symbol).font(SpotType.attachmentTile).modifier(SpotSecondaryText()))
                .spotShown(isQuiet)
        }
        .frame(width: SpotTokens.attachmentIcon, height: SpotTokens.attachmentIcon)
    }

    @ViewBuilder
    private var kindMark: some View {
        if let badge {
            SpotLeafBadge(side: SpotTokens.badge(on: SpotTokens.attachmentCard), radius: SpotTokens.attachmentIconRadius, font: SpotType.attachmentBadge) { glyph(of: badge) }
                .padding(SpotTokens.attachmentInset)
                .transition(.opacity)
        }
    }

    @ViewBuilder
    private func glyph(of badge: Thing.Kind.Badge) -> some View {
        switch badge {
        case .symbol(let symbol): Image(systemName: symbol)
        case .letter(let letter): Text(verbatim: letter)
        }
    }
}
