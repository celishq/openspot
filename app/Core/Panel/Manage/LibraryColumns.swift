import Foundation

public struct LibraryColumns: Equatable, Codable, Sendable {
    public var sidebar: CGFloat
    public var list: CGFloat?
    public var pane: CGFloat
    public var isPaneShown: Bool

    public init(sidebar: CGFloat = SpotTokens.manageSidebar, list: CGFloat? = nil, pane: CGFloat = SpotTokens.libraryPaneWidth, isPaneShown: Bool = true) {
        self.sidebar = sidebar
        self.list = list
        self.pane = pane
        self.isPaneShown = isPaneShown
    }

    public func list(in width: CGFloat) -> CGFloat {
        list ?? max(SpotTokens.manageContentMin, width - sidebar - width * SpotTokens.libraryInspectorShare - (isPaneShown ? pane : 0))
    }

    public func inspector(in width: CGFloat) -> CGFloat {
        width - sidebar - list(in: width) - (isPaneShown ? pane : 0)
    }

    public func panelOrigin(in width: CGFloat, top: CGFloat) -> CGPoint {
        CGPoint(x: width - pane + (pane - SpotTokens.panelWidth) / 2 - SpotTokens.halo, y: top + SpotTokens.manageMargin - SpotTokens.halo)
    }
}
