import Foundation

public struct PanelScene: Equatable, Sendable {
    public enum ArrangeMode: Equatable, Sendable {
        case quick
        case hub
    }

    public let arranging: ArrangeMode?
    public let search: String?
    public let isLight: Bool
    public let at: String?
    public let tab: HubTab?
    public let grouping: HubGrouping?
    public let hidesPane: Bool
    public let hidesList: Bool
    public let menuAt: CGPoint?
    public let actionsAt: CGPoint?
    public let isSmallest: Bool
    public let dragged: String?
    public let dragAt: CGPoint?
    public let place: SpotPlace?
    public let folded: [String]
    public let dragFrom: CGPoint?
    public let point: PanelCell?
    public let zoom: HubZoom?
    public let opened: String?
    public let showsPeek: Bool

    public init(arranging: ArrangeMode? = nil, search: String? = nil, isLight: Bool = false, at: String? = nil, tab: HubTab? = nil, grouping: HubGrouping? = nil, hidesPane: Bool = false, hidesList: Bool = false, menuAt: CGPoint? = nil, actionsAt: CGPoint? = nil, isSmallest: Bool = false, dragged: String? = nil, dragAt: CGPoint? = nil, place: SpotPlace? = nil, folded: [String] = [], dragFrom: CGPoint? = nil, point: PanelCell? = nil, zoom: HubZoom? = nil, opened: String? = nil, showsPeek: Bool = false) {
        self.arranging = arranging
        self.search = search
        self.isLight = isLight
        self.at = at
        self.tab = tab
        self.grouping = grouping
        self.hidesPane = hidesPane
        self.hidesList = hidesList
        self.menuAt = menuAt
        self.actionsAt = actionsAt
        self.isSmallest = isSmallest
        self.dragged = dragged
        self.dragAt = dragAt
        self.place = place
        self.folded = folded
        self.dragFrom = dragFrom
        self.point = point
        self.zoom = zoom
        self.opened = opened
        self.showsPeek = showsPeek
    }
}
