import Foundation

public struct CardFit: Equatable, Sendable {
    public let size: SpotSize
    public let scale: CGFloat
    public let rect: CGRect

    public init(size: SpotSize, tileWidth: CGFloat) {
        let box = Self.area(tileWidth: tileWidth)
        let inset = 2 * SpotTokens.hubTileInset
        let full = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        let scale = min(1, (box.width - inset) / full.width, (box.height - inset) / full.height)
        self.size = size
        self.scale = scale
        rect = CGRect(x: (box.width - full.width * scale) / 2, y: (box.height - full.height * scale) / 2, width: full.width * scale, height: full.height * scale)
    }

    public static func area(tileWidth: CGFloat) -> CGSize {
        let inset = 2 * SpotTokens.hubTileInset
        let wide = SpotTokens.width(columns: SpotSize.wide.columns) / SpotTokens.height(rows: SpotSize.wide.rows)
        return CGSize(width: tileWidth, height: (tileWidth - inset) / wide + inset)
    }

    public var corner: CGFloat {
        SpotTokens.corner(for: size) * scale
    }
}
