import Foundation

public struct MenuDrag: Equatable, Sendable {
    public let from: Int
    public let lift: CGFloat
    private let rows: Range<Int>

    private static var step: CGFloat { SpotTokens.menuRow + SpotTokens.menuRowGap }

    public init?(from: Int, lift: CGFloat, rows: Range<Int>?) {
        guard let rows, rows.contains(from) else { return nil }
        self.from = from
        self.lift = lift
        self.rows = rows
    }

    public var to: Int {
        min(max(from + Int((lift / Self.step).rounded()), rows.lowerBound), rows.upperBound - 1)
    }

    public var place: CGFloat {
        min(max(lift, CGFloat(rows.lowerBound - from) * Self.step), CGFloat(rows.upperBound - 1 - from) * Self.step)
    }

    public var slot: CGFloat {
        CGFloat(to - from) * Self.step
    }

    public func offset(of index: Int) -> CGFloat {
        index == from ? place : Self.shift(of: index, from: from, to: to)
    }

    public static func shift(of index: Int, from: Int, to: Int) -> CGFloat {
        if from < to, index > from, index <= to { return -step }
        if to < from, index >= to, index < from { return step }
        return 0
    }
}
