import Foundation

public struct LibraryColumns: Equatable, Codable, Sendable {
    public var list: CGFloat?
    public var pane: CGFloat
    public var isPaneShown: Bool
    public var zoom: LibraryZoom

    public init(list: CGFloat? = nil, pane: CGFloat = LibraryColumns.paneWidths.lowerBound, isPaneShown: Bool = true, zoom: LibraryZoom = .fit) {
        self.list = list
        self.pane = pane
        self.isPaneShown = isPaneShown
        self.zoom = zoom
    }

    public var shownPane: CGFloat {
        isPaneShown ? pane : 0
    }

    public func split(in width: CGFloat) -> LibrarySplit {
        let inset = SpotTokens.librarySidebarInset
        let least = Self.detailsWidths.lowerBound
        let half = (width - (isPaneShown ? Self.paneWidths.upperBound : 0)) / 2 - inset
        let listRoom = min(half, width - inset - least - shownPane)
        let list = max(Self.listWidths.lowerBound, min(self.list ?? Self.listWidths.upperBound, listRoom))
        let pane = isPaneShown ? max(Self.paneWidths.lowerBound, min(self.pane, width - inset - least - list)) : self.pane
        return LibrarySplit(list: list, details: width - inset - list - (isPaneShown ? pane : 0), pane: pane)
    }

    public static var listWidths: ClosedRange<CGFloat> {
        SpotTokens.libraryListMin...SpotTokens.libraryListMax
    }

    public static var detailsWidths: ClosedRange<CGFloat> {
        SpotTokens.libraryDetailsMin...SpotTokens.libraryDetailsMax
    }

    public static var paneWidths: ClosedRange<CGFloat> {
        let least = SpotTokens.width(columns: PanelLayout.widths[0]) + 2 * SpotTokens.libraryMargin
        return least...least + SpotTokens.libraryPaneRoom
    }

    public static var windowWidths: ClosedRange<CGFloat> {
        let inset = SpotTokens.librarySidebarInset
        return listWidths.lowerBound + inset + detailsWidths.lowerBound + paneWidths.lowerBound...listWidths.upperBound + inset + detailsWidths.upperBound + paneWidths.upperBound
    }
}
