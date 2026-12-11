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

    public func list(in width: CGFloat) -> CGFloat {
        list ?? min(SpotTokens.libraryContentMax, max(SpotTokens.libraryContentMin, width - width * SpotTokens.libraryDetailsShare - (isPaneShown ? pane : 0)))
    }

    public func details(in width: CGFloat) -> CGFloat {
        width - list(in: width) - (isPaneShown ? pane : 0)
    }

    public func fitted(in width: CGFloat) -> LibraryColumns {
        var next = self
        let shownPane = isPaneShown ? pane : 0
        let half = (width - (isPaneShown ? Self.paneWidths.upperBound : 0)) / 2 - SpotTokens.librarySidebarInset
        let listRoom = max(SpotTokens.libraryContentMin, min(half, width - SpotTokens.librarySidebarInset - SpotTokens.libraryDetails - shownPane))
        if list(in: width) > listRoom { next.list = listRoom }
        guard isPaneShown else { return next }
        let paneRoom = max(Self.paneWidths.lowerBound, width - SpotTokens.librarySidebarInset - SpotTokens.libraryDetails - next.list(in: width))
        if pane > paneRoom { next.pane = paneRoom }
        return next
    }

    public static var paneWidths: ClosedRange<CGFloat> {
        let least = SpotTokens.width(columns: PanelLayout.widths[0]) + 2 * SpotTokens.libraryMargin
        return least...least + SpotTokens.libraryPaneRoom
    }

    public static var windowWidths: ClosedRange<CGFloat> {
        paneWidths.lowerBound + SpotTokens.librarySidebarInset + SpotTokens.libraryContentMin + SpotTokens.libraryDetails...paneWidths.upperBound + SpotTokens.libraryContentMax + SpotTokens.libraryDetailsMax
    }
}
