import Foundation

public enum SettingsPage: Hashable, Sendable {
    public enum Section: String, CaseIterable, Encodable, Identifiable, Sendable {
        case attention, general, keyboard, look, access, contextMenu = "context-menu"

        public var id: Self {
            self
        }

        public var title: String {
            switch self {
            case .attention: "Needs Attention"
            case .access: "Privacy"
            case .look: "Appearance"
            case .general: "General"
            case .keyboard: "Keyboard"
            case .contextMenu: "Context Menu"
            }
        }

        public var symbol: String {
            switch self {
            case .attention: "exclamationmark.triangle.fill"
            case .access: "checkmark.shield"
            case .look: "circle.lefthalf.filled"
            case .general: "gearshape"
            case .keyboard: "keyboard"
            case .contextMenu: "contextualmenu.and.cursorarrow"
            }
        }

        public var line: String {
            switch self {
            case .access: "Spots can use features of your Mac, such as the screen or your calendars, only after you allow Openspot to access them. Each spot gets only the access it needs."
            case .attention: ""
            case .look: ""
            case .general: ""
            case .keyboard: "Every key of Openspot and of your spots. A key that two of them take is marked."
            case .contextMenu: "The actions that a thing gets, such as a file or a link, in the order its menu shows them. Return runs the first."
            }
        }
    }

    case top(Section), account, accessOf(MacAccess), spotOf(String)

    public static let access = top(.access)
    public static let look = top(.look)
    public static let general = top(.general)

    public var place: String {
        switch self {
        case .accessOf(let access): "access/\(access.rawValue)"
        case .spotOf(let id): "spot/\(id)"
        case .account: "account"
        case .top(let section): section.rawValue
        }
    }
}
