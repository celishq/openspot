import OpenspotCore
import SwiftUI

struct SpotItemIcon: View {
    let icon: Icon?
    let size: CGFloat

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
        face.frame(width: size, height: size)
    }

    @ViewBuilder
    private var face: some View {
        switch icon {
        case .file, .image:
            if let icon { SpotFileIconView(icon: icon, size: size) }
        case .logo(let logo):
            LogoTile(logo: logo, side: size * IconBody.share)
        case .color(let hex):
            let side = size * SpotTokens.colorShare
            SpotRoundShape(radius: side * SpotTokens.colorCornerShare)
                .fill(PartColor(text: hex)?.colour ?? SpotTheme.ink)
                .frame(width: side, height: side)
        case .glyph(let glyph):
            if let picture = SpotGlyphPicture.image(glyph, side: size, fontSize: size * SpotType.itemGlyphShare) {
                Image(decorative: picture, scale: SpotGlyphPicture.scale)
            } else {
                Text(glyph).font(SpotType.itemGlyph(side: size))
            }
        case .symbol(let symbol):
            Image(systemName: symbol)
                .font(SpotType.itemSymbol(side: size))
                .foregroundStyle(SpotTheme.glassInk)
        case nil:
            EmptyView()
        }
    }
}

private struct SpotFileIconView: View {
    let icon: Icon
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
