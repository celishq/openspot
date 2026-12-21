import Foundation

enum AppSetting: String, CaseIterable {
    case panelKey = "panel-key", fixKey = "fix-key", restore = "restore-within", undo = "undo-within", slow, login, autoUpdate = "auto-update", link, theme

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
        case .link: "Use openspot in Terminal"
        case .theme: "Theme"
        }
    }

    var detail: String? {
        switch self {
        case .slow: "Plays every animation ten times slower"
        case .restore: "How long Openspot remembers where you were after you click away"
        case .undo: "How long you have to undo a deletion"
        case .autoUpdate: "If this is off, Openspot only tells you about a new version"
        case .link: "The command line tool"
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
        case .theme: "paintpalette"
        }
    }

    var kind: SettingRow.Kind {
        switch self {
        case .panelKey, .fixKey: .key
        case .slow, .login, .autoUpdate, .link: .toggle
        case .restore, .undo, .theme: .choice
        }
    }

    var section: SettingsPage.Section {
        switch self {
        case .panelKey, .fixKey: .keyboard
        case .theme: .look
        case .restore, .undo, .login, .autoUpdate, .link: .general
        case .slow: .developer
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
            guard values[setting] != nil else { return nil }
            return SettingRow(spot: ReservedSetting.appSpot, name: name, key: setting.rawValue, title: setting.title, value: values[setting], kind: setting.kind, section: setting.section, icon: setting.icon, detail: setting.detail, options: setting.options)
        }
    }
}
