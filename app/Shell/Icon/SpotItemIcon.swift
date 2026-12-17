import OpenspotCore
import SwiftUI

struct SpotItemIcon: View {
    let icon: FileIcon?
    let glyph: String?
    let symbol: String?
    let size: CGFloat
    let color: String?

    init(item: SpotItem, size: CGFloat) {
        self.init(picture: item.picture, size: size)
    }

    init(picture: Icon?, size: CGFloat) {
        self.init(icon: picture?.fileIcon, glyph: picture?.glyph, symbol: picture?.symbol, size: size, color: picture?.color)
    }

    init(icon: FileIcon?, glyph: String?, symbol: String?, size: CGFloat, color: String? = nil) {
        self.icon = icon
        self.glyph = glyph
        self.symbol = symbol
        self.size = size
        self.color = color
    }

    init(color: String, size: CGFloat) {
        self.init(icon: nil, glyph: nil, symbol: nil, size: size, color: color)
    }

    static func prepare(_ items: ArraySlice<SpotItem>, size: CGFloat) {
        SpotGlyphPicture.prepare(items.compactMap(\.glyph), side: size, fontSize: size * SpotType.itemGlyphShare)
    }

    static func prepare(glyphs: [String], size: CGFloat) {
        SpotGlyphPicture.prepare(glyphs, side: size, fontSize: size * SpotType.itemGlyphShare)
    }

    static func bind(glyphs: [String]) {
        SpotGlyphShelf.bind(glyphs, side: SpotTokens.listIconSize, fontSize: SpotTokens.listIconSize * SpotType.itemGlyphShare)
    }

    var body: some View {
        if let color {
            let side = size * SpotTokens.colorShare
            SpotRoundShape(radius: side * SpotTokens.colorCornerShare)
                .fill(PartColor(text: color)?.colour ?? SpotTheme.ink)
                .frame(width: side, height: side)
                .frame(width: size, height: size)
        } else if case .logo(let logo)? = icon {
            LogoTile(logo: logo, side: size * IconBody.share)
                .frame(width: size, height: size)
        } else if let icon {
            SpotFileIconView(icon: icon, size: size)
        } else if let glyph, let picture = SpotGlyphPicture.image(glyph, side: size, fontSize: size * SpotType.itemGlyphShare) {
            Image(decorative: picture, scale: SpotGlyphPicture.scale)
                .frame(width: size, height: size)
        } else if let glyph {
            Text(glyph)
                .font(SpotType.itemGlyph(side: size))
                .frame(width: size, height: size)
        } else if let symbol {
            Image(systemName: symbol)
                .font(SpotType.itemSymbol(side: size))
                .foregroundStyle(SpotTheme.glassInk)
                .frame(width: size, height: size)
        }
    }
}

private struct SpotFileIconView: View {
    let icon: FileIcon
    let size: CGFloat
    @State private var loaded: CGImage?

    var body: some View {
        Group {
            if let image = SpotIconStore.shared.cached(icon) ?? loaded {
                Image(decorative: image, scale: SpotTokens.pictureScale)
                    .resizable()
                    .interpolation(.high)
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .spotLoad(id: icon, isDue: SpotIconStore.shared.cached(icon) == nil) {
            loaded = await SpotIconStore.shared.image(icon)
        }
    }
}
