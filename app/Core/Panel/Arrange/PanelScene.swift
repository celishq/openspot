import Foundation

public struct PanelScene: Equatable, Sendable {
    public let arranging: ArrangeMode?
    public let search: String?
    public let isLight: Bool
    public let at: String?
    public let tab: LibraryTab?
    public let view: LibraryLayout?
    public let grouping: LibraryGrouping?
    public let hidesPane: Bool
    public let hidesList: Bool
    public let showsSigners: Bool
    public let menuAt: CGPoint?
    public let actionsAt: CGPoint?
    public let isSmallest: Bool
    public let dragged: String?
    public let dragAt: CGPoint?
    public let place: SpotPlace?
    public let folded: [String]
    public let dragFrom: CGPoint?
    public let point: PanelCell?
    public let zoom: LibraryZoom?

    public init(arranging: ArrangeMode? = nil, search: String? = nil, isLight: Bool = false, at: String? = nil, tab: LibraryTab? = nil, view: LibraryLayout? = nil, grouping: LibraryGrouping? = nil, hidesPane: Bool = false, hidesList: Bool = false, showsSigners: Bool = false, menuAt: CGPoint? = nil, actionsAt: CGPoint? = nil, isSmallest: Bool = false, dragged: String? = nil, dragAt: CGPoint? = nil, place: SpotPlace? = nil, folded: [String] = [], dragFrom: CGPoint? = nil, point: PanelCell? = nil, zoom: LibraryZoom? = nil) {
        self.arranging = arranging
        self.search = search
        self.isLight = isLight
        self.at = at
        self.tab = tab
        self.view = view
        self.grouping = grouping
        self.hidesPane = hidesPane
        self.hidesList = hidesList
        self.showsSigners = showsSigners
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
    }
}
