import Foundation

public struct PanelScene: Equatable, Sendable {
    public let arranging: ArrangeMode?
    public let search: String?
    public let isLight: Bool
    public let at: String?
    public let isOpen: Bool
    public let view: ManageLayout?
    public let grouping: ManageGrouping?

    public init(arranging: ArrangeMode? = nil, search: String? = nil, isLight: Bool = false, at: String? = nil, isOpen: Bool = false, view: ManageLayout? = nil, grouping: ManageGrouping? = nil) {
        self.arranging = arranging
        self.search = search
        self.isLight = isLight
        self.at = at
        self.isOpen = isOpen
        self.view = view
        self.grouping = grouping
    }
}
