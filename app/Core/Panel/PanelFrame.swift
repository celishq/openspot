import Foundation

public struct PanelFrame: Sendable, Equatable {
    public struct Cover: Sendable, Equatable {
        public let screen: ScreenPlace.Screen
        public let home: CGSize

        public init(screen: ScreenPlace.Screen, home: CGSize) {
            self.screen = screen
            self.home = home
        }
    }

    public struct Change: Sendable, Equatable {
        public var frame: CGRect?
        public var origin: CGPoint?
        public var offset: CGPoint?
        public var cover: Cover?
        public var isUncovered: Bool

        public init(frame: CGRect? = nil, origin: CGPoint? = nil, offset: CGPoint? = nil, cover: Cover? = nil, isUncovered: Bool = false) {
            self.frame = frame
            self.origin = origin
            self.offset = offset
            self.cover = cover
            self.isUncovered = isUncovered
        }
    }

    public var keptTop: CGPoint?
    public private(set) var reached: CGRect?
    private var coverRest: CGRect?
    private var reachRest: CGRect?
    private var placedOrigin = CGPoint.zero

    public init(keptTop: CGPoint? = nil) {
        self.keptTop = keptTop
    }

    public var isCovering: Bool { coverRest != nil }

    public func rest(in frame: CGRect) -> CGRect {
        reachRest ?? frame
    }

    public func top(in frame: CGRect) -> CGPoint {
        let rest = rest(in: frame)
        return CGPoint(x: rest.midX, y: rest.maxY)
    }

    public func contentFrame(in frame: CGRect, offset: CGPoint, size: CGSize) -> CGRect {
        reachRest ?? CGRect(x: frame.minX + offset.x, y: frame.maxY - offset.y - size.height, width: size.width, height: size.height)
    }

    public func hasRoomRight(of sheet: CGRect, for width: CGFloat, frame: CGRect, area: CGRect?) -> Bool {
        guard let area else { return true }
        let rest = rest(in: frame)
        return rest.minX + sheet.maxX + width <= area.maxX || rest.minX + sheet.minX - width < area.minX
    }

    public mutating func reach(_ rect: CGRect?, frame: CGRect) -> Change? {
        reached = rect
        guard coverRest == nil else { return nil }
        let rest = rest(in: frame)
        guard let rect else {
            guard reachRest != nil else { return nil }
            reachRest = nil
            return Change(frame: rest, offset: .zero)
        }
        reachRest = rest
        let content = CGRect(x: rest.minX + rect.minX, y: rest.maxY - rect.maxY, width: rect.width, height: rect.height)
        let next = rest.union(content)
        return Change(frame: next, offset: CGPoint(x: rest.minX - next.minX, y: next.maxY - rest.maxY))
    }

    public mutating func reachAgain(in frame: CGRect) -> Change? {
        guard let reached else { return nil }
        return reach(reached, frame: frame)
    }

    public mutating func unreach(frame: CGRect) -> Change? {
        guard coverRest == nil else { return nil }
        return reach(nil, frame: frame)
    }

    public mutating func layOut(size: CGSize, frame: CGRect, screens: [ScreenPlace.Screen], fallback: ScreenPlace.Screen?, pointer: CGPoint) -> Change? {
        let rest = coverRest ?? reachRest ?? frame
        reachRest = nil
        let next = CGRect(x: rest.midX - size.width / 2, y: rest.maxY - size.height, width: size.width, height: size.height)
        guard coverRest != nil else { return Change(frame: next, offset: .zero) }
        coverRest = next
        return cover(next, screens: screens, fallback: fallback, pointer: pointer)
    }

    public mutating func place(window: CGRect?, frame: CGRect, screens: [ScreenPlace.Screen], fallback: ScreenPlace.Screen?, pointer: CGPoint) -> Change? {
        let rest = coverRest ?? frame
        let top = coverRest == nil ? keptTop : nil
        guard let origin = ScreenPlace(screens: screens).origin(of: rest.size, keptTop: top, window: window, pointer: pointer) else { return nil }
        guard coverRest != nil else { return Change(origin: origin) }
        let covered = CGRect(origin: origin, size: rest.size)
        coverRest = covered
        return cover(covered, screens: screens, fallback: fallback, pointer: pointer)
    }

    public mutating func arrange(frame: CGRect, screens: [ScreenPlace.Screen], fallback: ScreenPlace.Screen?, pointer: CGPoint) -> Change? {
        guard coverRest == nil else { return nil }
        let rest = rest(in: frame)
        let origin = ScreenPlace(screens: screens).origin(of: rest.size, window: rest, pointer: pointer)
        let covered = CGRect(origin: origin ?? rest.origin, size: rest.size)
        coverRest = covered
        reachRest = nil
        return cover(covered, screens: screens, fallback: fallback, pointer: pointer)
    }

    public mutating func endArranging(home: CGSize) -> Change? {
        guard let rest = coverRest else { return nil }
        coverRest = nil
        return Change(frame: rest.offsetBy(dx: home.width, dy: -home.height), offset: .zero, isUncovered: true)
    }

    private func cover(_ rest: CGRect, screens: [ScreenPlace.Screen], fallback: ScreenPlace.Screen?, pointer: CGPoint) -> Change? {
        let middle = CGPoint(x: rest.midX, y: rest.midY)
        guard let shown = screens.first(where: { $0.frame.contains(middle) }) ?? fallback else { return nil }
        let area = shown.area
        let home = ScreenPlace(screens: screens).origin(of: rest.size, keptTop: keptTop, window: rest, pointer: pointer) ?? rest.origin
        let offset = CGPoint(x: SpotTokens.arrangePanelLeft, y: area.maxY - rest.maxY)
        return Change(frame: area, offset: offset, cover: Cover(screen: shown, home: CGSize(width: home.x - rest.minX, height: rest.minY - home.y)))
    }

    public mutating func placed(at origin: CGPoint) {
        placedOrigin = origin
    }

    public mutating func move(to origin: CGPoint) -> Bool {
        guard origin != placedOrigin else { return false }
        let delta = CGSize(width: origin.x - placedOrigin.x, height: origin.y - placedOrigin.y)
        placedOrigin = origin
        guard coverRest == nil else { return false }
        reachRest?.origin.x += delta.width
        reachRest?.origin.y += delta.height
        return true
    }

    public mutating func resetPlace(frame: CGRect, screens: [ScreenPlace.Screen], pointer: CGPoint) -> Change? {
        guard coverRest == nil else { return nil }
        let rest = rest(in: frame)
        guard let origin = ScreenPlace(screens: screens).origin(of: rest.size, window: rest, pointer: pointer) else { return nil }
        return moveRest(to: origin, frame: frame)
    }

    public mutating func moveRest(to origin: CGPoint, frame: CGRect) -> Change? {
        let rest = rest(in: frame)
        guard origin != rest.origin else { return nil }
        reachRest?.origin = origin
        return Change(origin: CGPoint(x: frame.minX + origin.x - rest.minX, y: frame.minY + origin.y - rest.minY))
    }
}
