import OpenspotCore
import SwiftUI

struct SpotAttachmentCard: View, Equatable {
    let icon: Icon
    var badge: Thing.Kind.Badge? = nil
    var isQuiet = false
    var isLoading = false
    var side = SpotTokens.attachmentCard

    private var scale: CGFloat { SpotTokens.cardScale(on: side) }

    var body: some View {
        let radius = SpotTokens.attachmentCardRadius * scale
        let shape = SpotRoundShape(radius: radius)
        ZStack {
            picture
                .modifier(SpotPulse(isActive: isLoading))
                .id(icon.pictureID)
                .transition(.opacity)
        }
        .frame(width: side, height: side)
        .background {
            shape.fill(SpotTheme.attachmentFace)
                .shadow(color: SpotTheme.attachmentFarShadow.color, radius: SpotTokens.attachmentFarShadowRadius * scale, y: SpotTokens.attachmentFarShadowDrop * scale)
                .shadow(color: SpotTheme.attachmentNearShadow.color, radius: SpotTokens.attachmentNearShadowRadius * scale, y: SpotTokens.attachmentNearShadowDrop * scale)
                .spotShown(!isQuiet && icon.logo == nil)
        }
        .overlay(SpotRoundShape(radius: radius + SpotTokens.attachmentBorder).strokeBorder(SpotTheme.attachmentRim, lineWidth: SpotTokens.attachmentBorder).padding(-SpotTokens.attachmentBorder).spotShown(!isQuiet && icon.logo == nil))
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
        let side = SpotTokens.attachmentIcon * scale
        switch icon {
        case .logo(let logo): LogoTile(logo: logo, side: self.side)
        case .color: SpotItemIcon(icon: icon, size: side)
        case .glyph(let glyph):
            Text(verbatim: glyph)
                .font(SpotType.itemGlyph(side: side))
                .frame(width: side, height: side)
        default:
            fileFace
                .frame(width: side, height: side)
                .clipShape(SpotRoundShape(radius: SpotTokens.attachmentIconRadius * scale))
        }
    }

    @ViewBuilder
    private var fileFace: some View {
        let size = SpotTokens.attachmentIcon * scale / IconBody.share
        if case .file(let path)? = icon.fileIcon {
            SpotNativeIcon(path: path, size: size)
        } else {
            SpotItemIcon(icon: icon, size: size)
        }
    }

    private func tile(_ symbol: String) -> some View {
        let tile = SpotRoundShape(radius: SpotTokens.attachmentIconRadius * scale)
        return ZStack {
            tile.fill(LinearGradient(colors: [SpotTheme.attachmentTileTop.color, SpotTheme.attachmentTileBottom.color], startPoint: .top, endPoint: .bottom))
                .overlay(Image(systemName: symbol).font(SpotType.attachmentTile(on: side)).foregroundStyle(SpotTheme.attachmentTileInk))
                .spotShown(!isQuiet)
            tile.fill(SpotTheme.attachmentQuietFill)
                .overlay(Image(systemName: symbol).font(SpotType.attachmentTile(on: side)).modifier(SpotSecondaryText()))
                .spotShown(isQuiet)
        }
        .frame(width: SpotTokens.attachmentIcon * scale, height: SpotTokens.attachmentIcon * scale)
    }

    @ViewBuilder
    private var kindMark: some View {
        if let badge {
            SpotLeafBadge(side: SpotTokens.badge(on: side), radius: SpotTokens.attachmentIconRadius * scale, font: SpotType.attachmentBadge(on: side)) { glyph(of: badge) }
                .padding(SpotTokens.attachmentInset * scale)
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
