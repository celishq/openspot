import Foundation

public enum SettingsPage: Hashable, Sendable {
    public enum Section: String, CaseIterable, Encodable, Identifiable, Sendable {
        case attention, general, keyboard, look, access, contextMenu = "context-menu", developer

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
            case .developer: "Developer"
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
            case .developer: "hammer"
            }
        }

        public var summary: String {
            switch self {
            case .attention: "Spots that need you"
            case .access: "What your spots may use"
            case .look: "The theme of your panel"
            case .general: "Login, updates and more"
            case .keyboard: "Keys for Openspot and spots"
            case .contextMenu: "Actions for ⌘K on a thing"
            case .developer: "Stores, handle registries and slow motion"
            }
        }

        public var line: String {
            switch self {
            case .access: "Spots use features of your Mac, such as your calendars or the screen, only after you allow it. Each spot gets only what it needs."
            case .attention: ""
            case .look: ""
            case .general, .developer: ""
            case .keyboard: "Shortcuts for Openspot and your spots. A key that two of them use shows in red."
            case .contextMenu: "Press ⌘K on a link, a text or a file to see what you can do with it. Return runs the first action."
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
