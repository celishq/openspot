import Foundation

public struct LibraryColumns: Equatable, Codable, Sendable {
    public var list: CGFloat?
    public var pane: CGFloat
    public var isPaneShown: Bool

    public init(list: CGFloat? = nil, pane: CGFloat = LibraryColumns.paneWidths.lowerBound, isPaneShown: Bool = true) {
        self.list = list
        self.pane = pane
        self.isPaneShown = isPaneShown
    }

    public func list(in width: CGFloat) -> CGFloat {
        list ?? min(SpotTokens.libraryContentMax, max(SpotTokens.libraryContentMin, width - width * SpotTokens.libraryInspectorShare - (isPaneShown ? pane : 0)))
    }

    public func inspector(in width: CGFloat) -> CGFloat {
        width - list(in: width) - (isPaneShown ? pane : 0)
    }

    public static func paneWidths(columns: Int) -> ClosedRange<CGFloat> {
        let least = SpotTokens.width(columns: columns) + 2 * SpotTokens.libraryMargin
        return least...least + SpotTokens.libraryPaneRoom
    }

    public static func windowWidths(columns: Int) -> ClosedRange<CGFloat> {
        let pane = paneWidths(columns: columns)
        return pane.lowerBound + SpotTokens.libraryContentMin + SpotTokens.libraryInspector...pane.upperBound + SpotTokens.libraryContentMax + SpotTokens.libraryInspectorMax
    }

    public static func fit(window width: CGFloat, columns: Int) -> CGFloat {
        let widths = windowWidths(columns: columns)
        return min(max(width, widths.lowerBound), widths.upperBound)
    }

    public static var paneWidths: ClosedRange<CGFloat> {
        paneWidths(columns: SpotTokens.layout.columns)
    }

    public static var windowWidths: ClosedRange<CGFloat> {
        windowWidths(columns: SpotTokens.layout.columns)
    }
}
