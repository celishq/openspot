import Foundation

enum AppSetting: String, CaseIterable {
    case panelKey = "panel-key", fixKey = "fix-key", login, autoUpdate = "auto-update", restore = "restore-within", undo = "undo-within", slow, link, agentAccess = "agent-access", theme, registries, stores, channelsServer = "channels-server"

    static let name = "Openspot"

    var isKey: Bool {
        self == .panelKey || self == .fixKey
    }

    var toggle: AppSwitch? {
        AppSwitch(rawValue: rawValue)
    }

    var isInConfig: Bool {
        toggle == nil
    }

    var isReserved: Bool {
        self != .theme
    }

    var title: String {
        switch self {
        case .panelKey: "Open Openspot"
        case .fixKey: "Open a fix"
        case .restore: "Keep your place"
        case .undo: "Time to undo"
        case .slow: "Slow motion"
        case .login: "Open at login"
        case .autoUpdate: "Update automatically"
        case .link: "Use the openspot command"
        case .agentAccess: "Let your agents make and change spots"
        case .theme: "Theme"
        case .registries: "Handle registries"
        case .stores: "Stores"
        case .channelsServer: "Channels"
        }
    }

    var detail: String? {
        switch self {
        case .slow: "Plays every animation ten times slower"
        case .restore: "How long Openspot remembers where you were after you click away"
        case .undo: "How long you have to undo a deletion"
        case .autoUpdate: "If this is off, Openspot only tells you about a new version"
        case .agentAccess: "They won’t ask you first, so use only agents you trust"
        case .registries: "Domains that confirm a handle, in order, after the default"
        case .stores: "A relay lists the spots of a store, and a Blossom server holds their files. The Store shows each store in its own section"
        case .channelsServer: "Where your new channels take messages"
        default: nil
        }
    }

    var icon: String {
        switch self {
        case .panelKey: "keyboard"
        case .fixKey: "wrench.and.screwdriver"
        case .restore: "arrow.uturn.backward"
        case .undo: "timer"
        case .slow: "tortoise"
        case .login: "power"
        case .autoUpdate: "arrow.triangle.2.circlepath"
        case .link: "terminal"
        case .agentAccess: "sparkles"
        case .theme: "paintpalette"
        case .registries: "checkmark.seal"
        case .stores: "storefront"
        case .channelsServer: "tray.and.arrow.down"
        }
    }

    var kind: SettingRow.Kind {
        switch self {
        case .panelKey, .fixKey: .key
        case .slow, .login, .autoUpdate, .link, .agentAccess: .toggle
        case .restore, .undo, .theme: .choice
        case .channelsServer: .field
        case .registries, .stores: .list
        }
    }

    var section: SettingsPage.Section {
        switch self {
        case .panelKey, .fixKey: .keyboard
        case .theme: .look
        case .restore, .undo, .login, .autoUpdate, .slow: .general
        case .link, .agentAccess: .agents
        case .registries, .stores, .channelsServer: .servers
        }
    }

    var group: SettingRow.Group {
        switch self {
        case .restore, .undo: .titled("Time Limits")
        case .link: .titled("Terminal")
        default: .titled(nil)
        }
    }

    var options: [String] {
        switch self {
        case .restore: Config.restoreTimes.map(\.name)
        case .undo: Config.undoTimes.map(\.name)
        default: []
        }
    }

    static func rows(_ values: [AppSetting: String]) -> [SettingRow] {
        allCases.compactMap { setting in
            values[setting].map {
                SettingRow(spot: ReservedSetting.appSpot, name: name, key: setting.rawValue, title: setting.title, value: $0, kind: setting.kind, section: setting.section, icon: setting.icon, detail: setting.detail, options: setting.options, group: setting.group)
            }
        }
    }
}
