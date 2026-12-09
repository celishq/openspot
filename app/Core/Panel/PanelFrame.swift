import Foundation

public struct PanelFrame: Sendable, Equatable {
    public struct Change: Sendable, Equatable {
        public var frame: CGRect?
        public var origin: CGPoint?
        public var offset: CGPoint?
        public var home: CGSize?
        public var isLanded: Bool

        public init(frame: CGRect? = nil, origin: CGPoint? = nil, offset: CGPoint? = nil, home: CGSize? = nil, isLanded: Bool = false) {
            self.frame = frame
            self.origin = origin
            self.offset = offset
            self.home = home
            self.isLanded = isLanded
        }
    }

    public var keptTop: CGPoint?
    public private(set) var reached: CGRect?
    private var flightRest: CGRect?
    private var reachRest: CGRect?
    private var placedOrigin = CGPoint.zero

    public init(keptTop: CGPoint? = nil) {
        self.keptTop = keptTop
    }

    public var isFlying: Bool { flightRest != nil }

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
        guard flightRest == nil else { return nil }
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
        guard flightRest == nil else { return nil }
        return reach(nil, frame: frame)
    }

    public mutating func layOut(size: CGSize, frame: CGRect) -> Change? {
        let rest = flightRest ?? reachRest ?? frame
        reachRest = nil
        let next = CGRect(x: rest.midX - size.width / 2, y: rest.maxY - size.height, width: size.width, height: size.height)
        guard flightRest != nil else { return Change(frame: next, offset: .zero) }
        flightRest = next
        return nil
    }

    public mutating func place(window: CGRect?, frame: CGRect, screens: [ScreenPlace.Screen], pointer: CGPoint) -> Change? {
        let rest = flightRest ?? frame
        let top = flightRest == nil ? keptTop : nil
        guard let origin = ScreenPlace(screens: screens).origin(of: rest.size, keptTop: top, window: window, pointer: pointer) else { return nil }
        guard flightRest != nil else { return Change(origin: origin) }
        flightRest = CGRect(origin: origin, size: rest.size)
        return nil
    }

    public mutating func fly(frame: CGRect, to pane: CGRect) -> Change? {
        guard flightRest == nil else { return nil }
        let rest = rest(in: frame)
        flightRest = rest
        reachRest = nil
        return span(from: rest, to: pane)
    }

    public mutating func dock(frame: CGRect, in library: CGRect, at offset: CGPoint) -> Change {
        if flightRest == nil {
            flightRest = rest(in: frame)
            reachRest = nil
        }
        return Change(frame: library, offset: offset)
    }

    public func leave(to pane: CGRect) -> Change? {
        flightRest.map { span(from: $0, to: pane) }
    }

    private func span(from rest: CGRect, to pane: CGRect) -> Change {
        let span = rest.union(pane)
        return Change(
            frame: span,
            offset: CGPoint(x: pane.minX - span.minX, y: span.maxY - pane.maxY),
            home: CGSize(width: rest.minX - pane.minX, height: pane.maxY - rest.maxY)
        )
    }

    public mutating func land() -> Change? {
        guard let rest = flightRest else { return nil }
        flightRest = nil
        return Change(frame: rest, offset: .zero, isLanded: true)
    }

    public mutating func placed(at origin: CGPoint) {
        placedOrigin = origin
    }

    public mutating func move(to origin: CGPoint) -> Bool {
        guard origin != placedOrigin else { return false }
        let delta = CGSize(width: origin.x - placedOrigin.x, height: origin.y - placedOrigin.y)
        placedOrigin = origin
        guard flightRest == nil else { return false }
        reachRest?.origin.x += delta.width
        reachRest?.origin.y += delta.height
        return true
    }

    public mutating func resetPlace(frame: CGRect, screens: [ScreenPlace.Screen], pointer: CGPoint) -> Change? {
        guard flightRest == nil else { return nil }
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
