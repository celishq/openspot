import CoreGraphics

public struct SkinFrame: Equatable, Sendable {
    public private(set) var skin: Skin
    public let box: CGSize
    private let panel: CGSize
    private let card: CGSize
    private let facts: SkinAtlas.Facts
    private static let least = 24.0

    public init(skin: Skin, box: CGSize, panel: CGSize, card: CGSize = Skin.square, facts: SkinAtlas.Facts) {
        self.skin = skin
        self.box = box
        self.panel = panel
        self.card = card
        self.facts = facts
    }

    public static func box(aspect: Double, in room: CGSize) -> CGSize {
        let height = min(room.width / aspect, room.height)
        return CGSize(width: height * aspect, height: height)
    }

    private var part: CGRect { skin.shown(in: panel, card: card, facts: facts) }

    public var rect: CGRect {
        let part = part
        return CGRect(x: part.minX * box.width, y: part.minY * box.height, width: part.width * box.width, height: part.height * box.height)
    }

    public mutating func move(to point: CGPoint) {
        let part = part
        skin[.x] = Self.held(point.x / box.width, part.width)
        skin[.y] = Self.held(point.y / box.height, part.height)
    }

    public mutating func resize(from start: CGRect, side: CGVector, to point: CGPoint) {
        let fixed = CGPoint(x: start.midX - side.dx * start.width / 2, y: start.midY - side.dy * start.height / 2)
        let shape = start.width / max(start.height, 1)
        let wide = side.dx != 0 ? (point.x - fixed.x) * side.dx : 0
        let tall = side.dy != 0 ? (point.y - fixed.y) * side.dy * shape : 0
        let width = max(side.dx != 0 && side.dy != 0 ? max(wide, tall) : wide + tall, Self.least)
        take(width: min(width, Self.room(fixed.x, side.dx, box.width), Self.room(fixed.y, side.dy, box.height) * shape))
        let now = rect.size
        move(to: CGPoint(x: fixed.x + side.dx * now.width / 2, y: fixed.y + side.dy * now.height / 2))
    }

    public mutating func zoom(to width: Double, about point: CGPoint) {
        let was = rect
        let across = min(max((point.x - was.minX) / max(was.width, 1), 0), 1)
        let down = min(max((point.y - was.minY) / max(was.height, 1), 0), 1)
        take(width: min(width, box.width))
        let now = rect.size
        move(to: CGPoint(x: was.minX + across * was.width + (0.5 - across) * now.width, y: was.minY + down * was.height + (0.5 - down) * now.height))
    }

    public mutating func reset() {
        skin[.zoom] = 1
        skin[.x] = 0.5
        skin[.y] = 0.5
    }

    private mutating func take(width: Double) {
        skin[.zoom] = min(max(skin[.zoom] * rect.width / max(width, 1), skin.lay == .pieces ? 0.5 : 1), 5)
    }

    private static func held(_ value: Double, _ part: Double) -> Double {
        part >= 1 ? 0.5 : min(max(value, part / 2), 1 - part / 2)
    }

    private static func room(_ fixed: Double, _ side: Double, _ full: Double) -> Double {
        side < 0 ? fixed : side > 0 ? full - fixed : 2 * min(fixed, full - fixed)
    }
}
