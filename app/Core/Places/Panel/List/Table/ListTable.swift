import CoreGraphics

public struct ListTable: Equatable, Sendable {
    public let columns: [ListColumn]
    public let widths: [CGFloat]

    public func holds(_ item: SpotItem) -> Bool {
        columns.contains { !$0.text(of: item).isEmpty }
    }

    public func isLead(_ index: Int) -> Bool {
        index < SpotTokens.leadColumns
    }
}
