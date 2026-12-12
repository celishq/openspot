import Foundation

public enum HubGrouping: String, CaseIterable, Sendable {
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

    func groups(of items: [HubListItem]) -> [HubGroup] {
        switch self {
        case .none:
            [HubGroup(title: "", items: items)]
        case .location:
            HubLocation.allCases.map { location in HubGroup(title: location.title, items: items.filter { $0.location == location }) }.filter { !$0.items.isEmpty }
        case .panel:
            [
                HubGroup(title: "On the Panel", items: items.filter { $0.panel == .on }),
                HubGroup(title: HubGroup.offPanel, items: items.filter { $0.panel == .off }),
                HubGroup(title: HubGroup.inSearch, items: items.filter(\.isInSearch)),
            ].filter { !$0.items.isEmpty }
        }
    }
}
