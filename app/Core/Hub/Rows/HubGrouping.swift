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
            HubLocation.allCases.map { location in HubGroup(title: location.title, items: items.filter { $0.own?.location == location }) }.filter { !$0.items.isEmpty }
        case .panel:
            HubPlace.titles.map { title in HubGroup(title: title, items: items.filter { $0.place?.title == title }) }.filter { !$0.items.isEmpty }
        case .store:
            (PublishState.Group.allCases.map { group in HubGroup(title: group.title, items: items.filter { $0.own?.publishState?.group == group }) }
                + [HubGroup(title: HubLocation.openspot.title, items: items.filter { $0.own?.publishState == nil })]).filter { !$0.items.isEmpty }
        }
    }
}
