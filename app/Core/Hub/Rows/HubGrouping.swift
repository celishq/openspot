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
            [HubGroup(.all, items: items)]
        case .location:
            HubLocation.allCases.map { location in HubGroup(.location(location), items: items.filter { $0.own?.location == location }) }.filter { !$0.items.isEmpty }
        case .panel:
            HubPlace.Group.allCases.map { place in HubGroup(.place(place), items: items.filter { $0.place?.group == place }) }.filter { !$0.items.isEmpty }
        case .store:
            (PublishState.Group.allCases.map { state in HubGroup(.published(state), items: items.filter { $0.own?.publishState?.group == state }) }
                + [HubGroup(.location(.openspot), items: items.filter { $0.own?.publishState == nil })]).filter { !$0.items.isEmpty }
        }
    }
}
