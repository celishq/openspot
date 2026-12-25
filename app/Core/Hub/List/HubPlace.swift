import Foundation

public enum HubPlace: Equatable, Sendable {
    case onPanel
    case offPanel
    case search(SpotPlace)
    case background
    case turnedOff

    static let titles = [onPanel, offPanel, search(.search), background, turnedOff].map(\.title)

    init(withoutCard spot: Spot) {
        self = if spot.places.isEmpty, spot.commands.isEmpty, !spot.triggers.search {
            .background
        } else {
            .search(spot.uses.contains(.attachment) ? .attachment : .search)
        }
    }

    public var title: String {
        switch self {
        case .onPanel: "On the Panel"
        case .offPanel: "Off the Panel"
        case .search: "In Search"
        case .background: "In the Background"
        case .turnedOff: "Turned Off"
        }
    }

    public var note: String? {
        switch self {
        case .search: "Works from the search field. It has no card for the panel."
        case .background: "Works in the background. It has no card for the panel."
        case .onPanel, .offPanel, .turnedOff: nil
        }
    }

    public var hasPanelSwitch: Bool {
        self == .onPanel || self == .offPanel
    }

    func stage(isPaneShown: Bool) -> HubStage? {
        switch self {
        case .onPanel: isPaneShown ? .onPanel : .card
        case .offPanel: .card
        case .search(let place): .searchField(place)
        case .background, .turnedOff: nil
        }
    }
}
