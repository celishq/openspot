import Foundation

extension HubPlace {
    public enum Group: CaseIterable, Sendable {
        case onPanel, offPanel, search, background, turnedOff

        public var title: String {
            switch self {
            case .onPanel: "On the Panel"
            case .offPanel: "Off the Panel"
            case .search: "In Search"
            case .background: "In the Background"
            case .turnedOff: "Turned Off"
            }
        }
    }

    var group: Group {
        switch self {
        case .onPanel: .onPanel
        case .offPanel: .offPanel
        case .search: .search
        case .background: .background
        case .turnedOff: .turnedOff
        }
    }
}
