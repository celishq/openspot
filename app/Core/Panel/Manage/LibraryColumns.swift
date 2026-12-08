import Foundation

public struct LibraryColumns: Equatable, Codable, Sendable {
    public var sidebar: CGFloat
    public var list: CGFloat?
    public var pane: CGFloat

    public init(sidebar: CGFloat = SpotTokens.manageSidebar, list: CGFloat? = nil, pane: CGFloat = SpotTokens.libraryPaneWidth) {
        self.sidebar = sidebar
        self.list = list
        self.pane = pane
    }

    public func list(in width: CGFloat) -> CGFloat {
        list ?? SpotTokens.manageContentMin
    }

    public func panelOrigin(in width: CGFloat, top: CGFloat) -> CGPoint {
        CGPoint(x: width - pane + (pane - SpotTokens.panelWidth) / 2 - SpotTokens.halo, y: top + SpotTokens.manageMargin - SpotTokens.halo)
    }
}
