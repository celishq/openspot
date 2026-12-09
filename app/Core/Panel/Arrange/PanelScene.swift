import Foundation

public struct PanelScene: Equatable, Sendable {
    public let arranging: ArrangeMode?
    public let search: String?
    public let isLight: Bool
    public let at: String?
    public let showsStore: Bool
    public let tab: ManageTab?
    public let view: ManageLayout?
    public let grouping: ManageGrouping?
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

    public init(arranging: ArrangeMode? = nil, search: String? = nil, isLight: Bool = false, at: String? = nil, showsStore: Bool = false, tab: ManageTab? = nil, view: ManageLayout? = nil, grouping: ManageGrouping? = nil, hidesPane: Bool = false, hidesList: Bool = false, showsSigners: Bool = false, menuAt: CGPoint? = nil, actionsAt: CGPoint? = nil, isSmallest: Bool = false, dragged: String? = nil, dragAt: CGPoint? = nil, place: SpotPlace? = nil, folded: [String] = [], dragFrom: CGPoint? = nil, point: PanelCell? = nil) {
        self.arranging = arranging
        self.search = search
        self.isLight = isLight
        self.at = at
        self.showsStore = showsStore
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
    }
}
