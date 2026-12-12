import Foundation

public struct CardFit: Equatable, Sendable {
    public let size: SpotSize
    public let scale: CGFloat
    public let rect: CGRect

    public init(size: SpotSize, in box: CGSize, room: CGSize) {
        let full = CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
        let scale = min(1, room.width / full.width, room.height / full.height)
        self.size = size
        self.scale = scale
        rect = CGRect(x: (box.width - full.width * scale) / 2, y: (box.height - full.height * scale) / 2, width: full.width * scale, height: full.height * scale)
    }

    public var corner: CGFloat {
        SpotTokens.corner(for: size) * scale
    }
}
