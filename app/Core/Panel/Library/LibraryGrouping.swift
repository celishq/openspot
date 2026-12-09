import Foundation

public enum LibraryGrouping: String, CaseIterable, Sendable {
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

    func groups(of items: [LibraryListItem]) -> [LibraryGroup] {
        switch self {
        case .none:
            [LibraryGroup(title: "", items: items)]
        case .location:
            LibraryLocation.allCases.map { location in LibraryGroup(title: location.title, items: items.filter { $0.location == location }) }.filter { !$0.items.isEmpty }
        case .panel:
            [
                LibraryGroup(title: "On the Panel", items: items.filter(\.isOnPanel)),
                LibraryGroup(title: LibraryGroup.offPanel, items: items.filter { !$0.isOnPanel && !$0.isInSearch }),
                LibraryGroup(title: LibraryGroup.inSearch, items: items.filter(\.isInSearch)),
            ].filter { !$0.items.isEmpty }
        }
    }
}
