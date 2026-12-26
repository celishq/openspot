import Foundation

public enum SettingsPage: Hashable, Sendable {
    public enum Section: String, CaseIterable, Encodable, Identifiable, Sendable {
        case attention, account, general, keyboard, look, access, contextMenu = "context-menu", channels, agents, developer

        public static let groups: [[Section]] = [[.account], [.general, .look], [.keyboard, .contextMenu], [.channels, .agents, .access], [.developer]]

        public var id: Self {
            self
        }

        public var title: String {
            switch self {
            case .attention: "Needs Attention"
            case .account: "Account"
            case .access: "Privacy"
            case .look: "Appearance"
            case .general: "General"
            case .keyboard: "Keyboard"
            case .contextMenu: "Context Menu"
            case .channels: "Channels"
            case .agents: "Agents"
            case .developer: "Developer"
            }
        }

        public var symbol: String {
            switch self {
            case .attention: "exclamationmark.triangle.fill"
            case .account: "person.crop.circle"
            case .access: "checkmark.shield"
            case .look: "circle.lefthalf.filled"
            case .general: "gearshape"
            case .keyboard: "keyboard"
            case .contextMenu: "contextualmenu.and.cursorarrow"
            case .channels: "tray.and.arrow.down"
            case .agents: "sparkles"
            case .developer: "hammer"
            }
        }

        public var summary: String {
            switch self {
            case .attention: "Spots that need you"
            case .account: "Openspot Account"
            case .access: "What your spots may use"
            case .look: "The theme of your panel"
            case .general: "Login, updates and more"
            case .keyboard: "Keys for Openspot and spots"
            case .contextMenu: "Actions for ⌘K on a thing"
            case .channels: "Private addresses for your spots"
            case .agents: "Spots from Claude Code, Codex and more"
            case .developer: "Servers and slow motion"
            }
        }

        public var line: String {
            switch self {
            case .access: "Spots use features of your Mac, such as your calendars or the screen, only after you allow it. Each spot gets only what it needs."
            case .attention, .account: ""
            case .look: ""
            case .general, .developer: ""
            case .agents: "Ask your coding agent for a spot in any folder, such as “make a spot that shows my open pull requests”."
            case .channels: "Anything sent to a channel comes to the spots that use it. Only your Mac can read what waits there."
            case .keyboard: "Shortcuts for Openspot and your spots. A key that two of them use shows in orange."
            case .contextMenu: "Press ⌘K on a link, a text or a file to see what you can do with it. Return runs the first action."
            }
        }
    }

    case top(Section), accessOf(MacAccess), spotOf(String)

    public static let access = top(.access)
    public static let look = top(.look)
    public static let general = top(.general)
    public static let account = top(.account)

    public var place: String {
        switch self {
        case .accessOf(let access): "access/\(access.rawValue)"
        case .spotOf(let id): "spot/\(id)"
        case .top(let section): section.rawValue
        }
    }
}
