import Foundation

public struct SizeChoice: Equatable, Sendable {
    public let id: String
    public let start: SpotSize
    public var size: SpotSize
    public let choices: [SpotSize]
    private let rects: [SpotSize: CGRect]

    public init(id: String, start: SpotSize, rects: [SpotSize: CGRect], order: [SpotSize]) {
        self.id = id
        self.start = start
        size = start
        self.rects = rects
        choices = [start] + order.filter { $0 != start && rects[$0] != nil }
    }

    public init(id: String, start: SpotSize, choices: [SpotSize]) {
        let sizes = [start] + choices
        let rects = Dictionary(sizes.map { ($0, CGRect(x: 0, y: 0, width: SpotTokens.width(columns: $0.columns), height: SpotTokens.height(rows: $0.rows))) }) { first, _ in first }
        self.init(id: id, start: start, rects: rects, order: choices)
    }

    public func rect(of size: SpotSize) -> CGRect? {
        rects[size]
    }

    public func corner(movedBy translation: CGSize) -> CGPoint {
        let rect = rects[start] ?? .zero
        return CGPoint(x: rect.maxX + translation.width, y: rect.maxY + translation.height)
    }

    public func nearest(to point: CGPoint) -> SpotSize {
        choices.min { distance(from: point, to: $0) < distance(from: point, to: $1) } ?? start
    }

    private func distance(from point: CGPoint, to size: SpotSize) -> CGFloat {
        let rect = rects[size] ?? .zero
        return hypot(rect.maxX - point.x, rect.maxY - point.y)
    }
}
