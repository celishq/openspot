import Foundation

public struct PanelFrame: Sendable, Equatable {
    public struct Change: Sendable, Equatable {
        public var frame: CGRect?
        public var origin: CGPoint?
        public var offset: CGPoint?

        public init(frame: CGRect? = nil, origin: CGPoint? = nil, offset: CGPoint? = nil) {
            self.frame = frame
            self.origin = origin
            self.offset = offset
        }
    }

    public var keptTop: CGPoint?
    public private(set) var roomBelow: CGFloat = 0
    public private(set) var reached: CGRect?
    private var reachRest: CGRect?
    private var placedOrigin = CGPoint.zero

    public init(keptTop: CGPoint? = nil) {
        self.keptTop = keptTop
    }

    public func rest(in frame: CGRect) -> CGRect {
        reachRest ?? frame
    }

    public func top(in frame: CGRect) -> CGPoint {
        let rest = rest(in: frame)
        return CGPoint(x: rest.midX, y: rest.maxY)
    }

    public func contentFrame(in frame: CGRect, offset: CGPoint, size: CGSize) -> CGRect {
        reachRest.map(sevenRows) ?? CGRect(x: frame.minX + offset.x, y: frame.maxY - offset.y - size.height, width: size.width, height: size.height)
    }

    private func sevenRows(_ rest: CGRect) -> CGRect {
        CGRect(x: rest.minX, y: rest.minY + roomBelow, width: rest.width, height: rest.height - roomBelow)
    }

    public mutating func reachDown(frame: CGRect, screens: [ScreenPlace.Screen]) -> Change? {
        guard reachRest == nil else { return nil }
        let home = sevenRows(frame)
        guard let area = ScreenPlace(screens: screens).area(holding: home) else { return nil }
        let room = max(home.minY + SpotTokens.halo - area.minY, 0).rounded(.down)
        guard room != roomBelow else { return nil }
        roomBelow = room
        return Change(frame: CGRect(x: home.minX, y: home.minY - room, width: home.width, height: home.height + room), offset: .zero)
    }

    public func hasRoomRight(of sheet: CGRect, for width: CGFloat, frame: CGRect, area: CGRect?) -> Bool {
        guard let area else { return true }
        let rest = rest(in: frame)
        return rest.minX + sheet.maxX + width <= area.maxX || rest.minX + sheet.minX - width < area.minX
    }

    public mutating func reach(_ rect: CGRect?, frame: CGRect) -> Change? {
        reached = rect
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
        reach(nil, frame: frame)
    }

    public mutating func layOut(size: CGSize, frame: CGRect) -> Change? {
        let rest = reachRest ?? frame
        reachRest = nil
        return Change(frame: CGRect(x: rest.midX - size.width / 2, y: rest.maxY - size.height - roomBelow, width: size.width, height: size.height + roomBelow), offset: .zero)
    }

    public mutating func place(window: CGRect?, frame: CGRect, screens: [ScreenPlace.Screen], pointer: CGPoint) -> Change? {
        guard let origin = ScreenPlace(screens: screens).origin(of: sevenRows(frame).size, keptTop: keptTop, window: window, pointer: pointer) else { return nil }
        return Change(origin: CGPoint(x: origin.x, y: origin.y - roomBelow))
    }

    public mutating func placed(at origin: CGPoint) {
        placedOrigin = origin
    }

    public mutating func move(to origin: CGPoint) -> Bool {
        guard origin != placedOrigin else { return false }
        let delta = CGSize(width: origin.x - placedOrigin.x, height: origin.y - placedOrigin.y)
        placedOrigin = origin
        reachRest?.origin.x += delta.width
        reachRest?.origin.y += delta.height
        return true
    }

    public mutating func resetPlace(frame: CGRect, screens: [ScreenPlace.Screen], pointer: CGPoint) -> Change? {
        let home = sevenRows(rest(in: frame))
        guard let origin = ScreenPlace(screens: screens).origin(of: home.size, window: home, pointer: pointer) else { return nil }
        return moveRest(to: CGPoint(x: origin.x, y: origin.y - roomBelow), frame: frame)
    }

    public mutating func moveRest(to origin: CGPoint, frame: CGRect) -> Change? {
        let rest = rest(in: frame)
        guard origin != rest.origin else { return nil }
        reachRest?.origin = origin
        return Change(origin: CGPoint(x: frame.minX + origin.x - rest.minX, y: frame.minY + origin.y - rest.minY))
    }
}
