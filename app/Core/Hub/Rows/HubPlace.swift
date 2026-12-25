import Foundation

public enum HubPlace: Equatable, Sendable {
    case onPanel
    case offPanel
    case search(SpotPlace)
    case background
    case turnedOff

    init(withoutCard spot: Spot) {
        self = if spot.places.isEmpty, spot.commands.isEmpty, !spot.triggers.search {
            .background
        } else {
            .search(spot.uses.contains(.attachment) ? .attachment : .search)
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
