import Foundation

public struct SpotCarry: Equatable {
    public let entry: SpotsModel.Entry
    public let size: SpotSize
    public let look: SpotState?
    public var isOverPanel: Bool
    public internal(set) var isLanding = false
    var leavesSlot = false
    var isOverHideDrop = false
    public internal(set) var scale: CGFloat
    public let grab: CGPoint
    let isFromPage: Bool
    private(set) var home = CGPoint.zero

    public init(entry: SpotsModel.Entry, size: SpotSize, scale: CGFloat = 1) {
        self.entry = entry
        self.size = size
        self.scale = scale
        look = nil
        isOverPanel = true
        grab = scale == 1 ? .zero : CGPoint(x: 0.5, y: 0.5)
        isFromPage = false
    }

    init(entry: SpotsModel.Entry, size: SpotSize, look: SpotState?, at start: CGPoint, of source: CGRect?) {
        let full = Self.full(size)
        self.entry = entry
        self.size = size
        self.look = look
        isOverPanel = false
        isFromPage = source != nil
        scale = 1
        grab = if let card = source {
            CGPoint(x: min(max((start.x - card.minX) / card.width, 0), 1), y: min(max((start.y - card.minY) / card.height, 0), 1))
        } else {
            CGPoint(x: SpotTokens.cell / 2 / full.width, y: SpotTokens.cell / 2 / full.height)
        }
        home = corner(at: start)
    }

    mutating func goHome(to place: CGRect?) {
        if let place {
            home = corner(at: CGPoint(x: place.minX + grab.x * place.width, y: place.minY + grab.y * place.height))
        }
        isOverPanel = false
        scale = 1
    }

    func corner(at point: CGPoint) -> CGPoint {
        let full = Self.full(size)
        return CGPoint(x: point.x - grab.x * full.width, y: point.y - grab.y * full.height)
    }

    private static func full(_ size: SpotSize) -> CGSize {
        CGSize(width: SpotTokens.width(columns: size.columns), height: SpotTokens.height(rows: size.rows))
    }
}
