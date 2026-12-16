import CoreGraphics

/// The areas of the zones that one press names, in their order. Zones that share a shortcut take turns.
struct Turns {
    private static let near: CGFloat = 2
    private let areas: [Area]

    /// Keeps the first of equal areas, since the second would leave the window where it is.
    init(_ areas: [Area]) {
        self.areas = areas.reduce(into: []) { kept, area in if !kept.contains(area) { kept.append(area) } }
    }

    /// The area after the one that the window is in, or the first one. `last` is the area of its last move, if it still
    /// is where that move left it, since an app can keep its window larger than the area.
    func next(after last: Area?, window: CGRect?, on displays: [CGRect]) -> Area? {
        let now = last.flatMap { areas.firstIndex(of: $0) } ?? window.flatMap { window in
            areas.firstIndex { area in displays.contains { Self.same(area.frame(in: $0), window) } }
        }
        return now.map { areas[($0 + 1) % areas.count] } ?? areas.first
    }

    static func same(_ one: CGRect, _ other: CGRect) -> Bool {
        zip([one.minX, one.minY, one.width, one.height], [other.minX, other.minY, other.width, other.height]).allSatisfy { abs($0 - $1) <= near }
    }
}
