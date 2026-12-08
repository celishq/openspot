import Foundation

public struct PanelScene: Equatable, Sendable {
    public let arranging: ArrangeMode?
    public let search: String?
    public let isLight: Bool
    public let at: String?
    public let showsStore: Bool
    public let view: ManageLayout?
    public let grouping: ManageGrouping?
    public let hidesPane: Bool
    public let menuAt: CGPoint?
    public let isSmallest: Bool

    public init(arranging: ArrangeMode? = nil, search: String? = nil, isLight: Bool = false, at: String? = nil, showsStore: Bool = false, view: ManageLayout? = nil, grouping: ManageGrouping? = nil, hidesPane: Bool = false, menuAt: CGPoint? = nil, isSmallest: Bool = false) {
        self.arranging = arranging
        self.search = search
        self.isLight = isLight
        self.at = at
        self.showsStore = showsStore
        self.view = view
        self.grouping = grouping
        self.hidesPane = hidesPane
        self.menuAt = menuAt
        self.isSmallest = isSmallest
    }
}
