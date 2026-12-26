import CoreGraphics

public struct RowDrag<Line: Hashable & Sendable>: Equatable, Sendable {
    public let held: Line
    public private(set) var lift: CGFloat = 0
    public private(set) var place: Int
    let from: Int
    let lines: [Line]
    private let steps: [CGFloat]
    private let movable: Range<Int>

    init?(_ held: Line, in lines: [Line], steps: [CGFloat], movable: Range<Int>) {
        guard let from = lines.firstIndex(of: held), movable.contains(from) else { return nil }
        self.held = held
        self.lines = lines
        self.steps = steps
        self.movable = movable
        self.from = from
        place = from
    }

    public var top: CGFloat {
        steps[..<from].reduce(0, +)
    }

    public var rest: CGFloat {
        travel(to: place)
    }

    public func lifted(by lift: CGFloat) -> RowDrag {
        var next = self
        next.lift = min(max(lift, travel(to: movable.lowerBound)), travel(to: movable.upperBound - 1))
        let down = (from + 1..<movable.upperBound).prefix { next.lift > travel(to: $0) - steps[$0] / 2 }.count
        let up = (movable.lowerBound..<from).reversed().prefix { next.lift < travel(to: $0) + steps[$0] / 2 }.count
        next.place = from + down - up
        return next
    }

    public func stepped(by step: Int) -> RowDrag? {
        guard movable.contains(from + step) else { return nil }
        var next = self
        next.place = from + step
        next.lift = next.rest
        return next
    }

    public func offset(of line: Line) -> CGFloat {
        if line == held { return lift }
        guard place != from, let index = lines.firstIndex(of: line) else { return 0 }
        if index > from, index <= place { return -steps[from] }
        if index >= place, index < from { return steps[from] }
        return 0
    }

    private func travel(to place: Int) -> CGFloat {
        place < from ? -steps[place..<from].reduce(0, +) : steps[(from + 1)..<(place + 1)].reduce(0, +)
    }
}

extension RowDrag where Line == Int {
    public init?(from: Int, step: CGFloat, rows: Range<Int>?) {
        guard let rows else { return nil }
        self.init(from, in: Array(0..<rows.upperBound), steps: Array(repeating: step, count: rows.upperBound), movable: rows)
    }

    public var move: (from: Int, to: Int)? {
        place == from ? nil : (from, place)
    }
}
