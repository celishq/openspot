import Foundation

public enum ManageGrouping: String, CaseIterable, Sendable {
    case none
    case location
    case panel

    public var title: String {
        switch self {
        case .none: "None"
        case .location: "Location"
        case .panel: "On the Panel"
        }
    }

    func groups(of items: [ManageItem]) -> [ManageGroup] {
        switch self {
        case .none:
            [ManageGroup(title: "", items: items)]
        case .location:
            ManageLocation.allCases.map { location in ManageGroup(title: location.title, items: items.filter { $0.location == location }) }.filter { !$0.items.isEmpty }
        case .panel:
            [
                ManageGroup(title: "On the Panel", items: items.filter(\.isOnPanel)),
                ManageGroup(title: ManageGroup.offPanel, items: items.filter { !$0.isOnPanel && !$0.isInSearch }),
                ManageGroup(title: ManageGroup.inSearch, items: items.filter(\.isInSearch)),
            ].filter { !$0.items.isEmpty }
        }
    }
}
