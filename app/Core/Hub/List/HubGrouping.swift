import Foundation

public enum HubGrouping: String, CaseIterable, Sendable {
    case none
    case location
    case panel
    case store

    public var title: String {
        switch self {
        case .none: "None"
        case .location: "Location"
        case .panel: "On the Panel"
        case .store: "In the Store"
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
                HubGroup(title: HubGroup.inBackground, items: items.filter { $0.stage == .background }),
            ].filter { !$0.items.isEmpty }
        case .store:
            (PublishState.Group.allCases.map { group in HubGroup(title: group.title, items: items.filter { $0.publishState?.group == group }) }
                + [HubGroup(title: HubLocation.openspot.title, items: items.filter { $0.publishState == nil })]).filter { !$0.items.isEmpty }
        }
    }
}
