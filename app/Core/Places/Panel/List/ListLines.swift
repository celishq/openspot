import CoreGraphics

public struct ListLines: Equatable, Sendable {
    public let rows: Int
    public let perLine: Int
    public let setsApart: Bool
    public let sections: Int
    public let headings: Int

    public static let none = ListLines()
    private static let roundingSlack: CGFloat = 0.5

    public init(rows: Int = 0, perLine: Int = 1, setsApart: Bool = false, sections: Int = 0, headings: Int = 0) {
        self.rows = rows
        self.perLine = perLine
        self.setsApart = setsApart
        self.sections = sections
        self.headings = headings
    }

    public var rowsHeight: CGFloat {
        let lines = CGFloat(max((rows + perLine - 1) / perLine, 1))
        let line = perLine > 1 ? SpotTokens.square(perLine: perLine) : SpotTokens.listRow
        return lines * line + (lines - 1) * SpotTokens.listRowGap - CGFloat(sections) * (SpotTokens.listRow - SpotTokens.listSection) - CGFloat(headings) * (SpotTokens.listRow - SpotTokens.listHeading)
    }

    public var height: CGFloat {
        rowsHeight + (setsApart ? SpotTokens.pinRuleRoom + SpotTokens.listRowGap : 0)
    }

    public func fits(in room: CGFloat = SpotTokens.listRoom) -> Bool {
        rowsHeight <= room + Self.roundingSlack
    }
}
