import CoreGraphics

public struct TileParts: Equatable, Sendable {
    public let card: CardFit
    public let name: CGRect
    public let caption: CGRect
    public let foot: CGRect

    public init(card size: SpotSize, in tile: CGSize, words: TileLayout.Words) {
        card = CardFit(size: size, tileWidth: tile.width)
        name = CGRect(x: 0, y: CardFit.area(tileWidth: tile.width).height + SpotTokens.hubTileInset, width: tile.width, height: words.title)
        let footHeight = Self.foot(words)
        foot = CGRect(x: 0, y: tile.height - footHeight, width: tile.width, height: footHeight)
        let top = name.maxY + SpotTokens.hubRowGap
        caption = CGRect(x: 0, y: top, width: tile.width, height: max(0, foot.minY - SpotTokens.hubTileInset - top))
    }

    static func height(tileWidth: CGFloat, lines: Int, hasFoot: Bool, words: TileLayout.Words) -> CGFloat {
        let named = CardFit.area(tileWidth: tileWidth).height + SpotTokens.hubTileInset + words.title
        let captioned = lines > 0 ? named + SpotTokens.hubRowGap + CGFloat(lines) * words.line : named
        return (hasFoot ? captioned + SpotTokens.hubTileInset + foot(words) : captioned).rounded(.up)
    }

    private static func foot(_ words: TileLayout.Words) -> CGFloat {
        words.line + 2 * SpotTokens.hubRowGap
    }
}
