import OpenspotCore
import SwiftUI

struct SpotAttachmentCard: View, Equatable {
    let look: AttachmentChip.Look
    var badge: Thing.Kind.Badge? = nil
    var isQuiet = false
    var isLoading = false
    var scale: CGFloat = 1

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.attachmentCardRadius)
        ZStack {
            picture
                .modifier(SpotPulse(isActive: isLoading))
                .id(look)
                .transition(.opacity)
        }
        .frame(width: SpotTokens.attachmentCard, height: SpotTokens.attachmentCard)
        .background {
            shape.fill(SpotTheme.attachmentFace)
                .shadow(color: SpotTheme.attachmentFarShadow.color, radius: SpotTokens.attachmentFarShadowRadius, y: SpotTokens.attachmentFarShadowDrop)
                .shadow(color: SpotTheme.attachmentNearShadow.color, radius: SpotTokens.attachmentNearShadowRadius, y: SpotTokens.attachmentNearShadowDrop)
                .spotShown(!isQuiet && !isLogo)
        }
        .overlay(SpotRoundShape(radius: SpotTokens.attachmentCardRadius + SpotTokens.attachmentBorder / scale).strokeBorder(SpotTheme.attachmentRim, lineWidth: SpotTokens.attachmentBorder / scale).padding(-SpotTokens.attachmentBorder / scale).spotShown(!isQuiet && !isLogo))
        .overlay(alignment: .bottomTrailing) { kindMark }
    }

    private var isLogo: Bool {
        if case .file(.logo) = look { true } else { false }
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
        case .file(.logo(let logo)):
            LogoTile(logo: logo, side: SpotTokens.attachmentCard)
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
                    .spotShown(!isQuiet)
                tile.fill(SpotTheme.attachmentQuietFill)
                    .overlay(Image(systemName: symbol).font(SpotType.attachmentTile).modifier(SpotSecondaryText()))
                    .spotShown(isQuiet)
            }
            .frame(width: SpotTokens.attachmentIcon, height: SpotTokens.attachmentIcon)
        }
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
