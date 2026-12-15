import Foundation

public struct SpotCarry: Equatable {
    public let entry: SpotsModel.Entry
    public let size: SpotSize
    public let face: ViewTree?
    public var isOverPanel: Bool
    var isOverHideDrop = false
    public internal(set) var scale: CGFloat
    public let grab: CGPoint
    let source: CardSource?
    private(set) var awayScale: CGFloat
    private(set) var home = CGPoint.zero

    public init(entry: SpotsModel.Entry, size: SpotSize, scale: CGFloat = 1) {
        self.entry = entry
        self.size = size
        self.scale = scale
        face = nil
        isOverPanel = true
        grab = scale == 1 ? .zero : CGPoint(x: 0.5, y: 0.5)
        source = nil
        awayScale = 1
    }

    init(entry: SpotsModel.Entry, size: SpotSize, face: ViewTree?, at start: CGPoint, of source: CardSource?) {
        let full = Self.full(size)
        self.entry = entry
        self.size = size
        self.face = face
        isOverPanel = false
        self.source = source
        awayScale = source?.scale ?? 1
        scale = awayScale
        grab = if let card = source?.rect {
            CGPoint(x: min(max((start.x - card.minX) / card.width, 0), 1), y: min(max((start.y - card.minY) / card.height, 0), 1))
        } else {
            CGPoint(x: SpotTokens.cell / 2 / full.width, y: SpotTokens.cell / 2 / full.height)
        }
        home = corner(at: start)
    }

    mutating func goHome(to place: CardSource?) {
        if let place {
            awayScale = place.scale
            home = corner(at: CGPoint(x: place.rect.minX + grab.x * place.rect.width, y: place.rect.minY + grab.y * place.rect.height))
        }
        isOverPanel = false
        scale = awayScale
    }

    func corner(at point: CGPoint) -> CGPoint {
        let full = Self.full(size)
        return CGPoint(x: point.x - grab.x * full.width, y: point.y - grab.y * full.height)
    }

    private static func full(_ size: SpotSize) -> CGSize {
        CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
    }
}
