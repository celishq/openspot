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

    public func offset(of index: Int) -> CGFloat {
        if index == from {
            return min(max(lift, CGFloat(rows.lowerBound - from) * Self.step), CGFloat(rows.upperBound - 1 - from) * Self.step)
        }
        if from < to, index > from, index <= to { return -Self.step }
        if to < from, index >= to, index < from { return Self.step }
        return 0
    }
}
