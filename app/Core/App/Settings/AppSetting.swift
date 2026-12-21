import Foundation

enum AppSetting: String, CaseIterable {
    case panelKey = "panel-key", fixKey = "fix-key", restore = "restore-within", undo = "undo-within", slow, login, autoUpdate = "auto-update", link, theme, registries, stores, relayServer = "relay-server", blossomServer = "blossom-server", registryServer = "registry-server", apiServer = "api-server"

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
        case .registries: "Handle registries"
        case .stores: "Stores"
        case .relayServer: "Relay"
        case .blossomServer: "Blossom server"
        case .registryServer: "Handle registry"
        case .apiServer: "API server"
        }
    }

    var detail: String? {
        switch self {
        case .slow: "Plays every animation ten times slower"
        case .restore: "How long Openspot remembers where you were after you click away"
        case .undo: "How long you have to undo a deletion"
        case .autoUpdate: "If this is off, Openspot only tells you about a new version"
        case .link: "The command line tool"
        case .registries: "Domains that confirm a handle, in order, after the default"
        case .stores: "A relay lists the spots of a store, and a Blossom server holds their files. The Store shows each store in its own section"
        case .relayServer: "Lists the spots of the default store"
        case .blossomServer: "Holds the files of the spots of the default store"
        case .registryServer: "Confirms a handle first"
        case .apiServer: "Answers the spots that use Openspot's services, such as Alerts"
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
        case .registries: "checkmark.seal"
        case .stores: "storefront"
        case .relayServer: "antenna.radiowaves.left.and.right"
        case .blossomServer: "externaldrive"
        case .registryServer: "person.text.rectangle"
        case .apiServer: "server.rack"
        }
    }

    var kind: SettingRow.Kind {
        switch self {
        case .panelKey, .fixKey: .key
        case .slow, .login, .autoUpdate, .link: .toggle
        case .restore, .undo, .theme: .choice
        case .registries, .stores: .list
        case .relayServer, .blossomServer, .registryServer, .apiServer: .field
        }
    }

    var section: SettingsPage.Section {
        switch self {
        case .panelKey, .fixKey: .keyboard
        case .theme: .look
        case .restore, .undo, .login, .autoUpdate, .link: .general
        case .slow, .registries, .stores, .relayServer, .blossomServer, .registryServer, .apiServer: .developer
        }
    }

    var options: [String] {
        switch self {
        case .restore: Config.restoreTimes.map(\.name)
        case .undo: Config.undoTimes.map(\.name)
        default: []
        }
    }

    var defaults: [AppSetting] {
        switch self {
        case .stores: [.relayServer, .blossomServer]
        case .registries: [.registryServer]
        default: []
        }
    }

    var form: ItemForm? {
        switch self {
        case .stores: ItemForm(title: "Add Store", fields: [
            ItemForm.Field(name: "relay", label: AppSetting.relayServer.title, required: true, placeholder: "wss://relay.example.com"),
            ItemForm.Field(name: "blossom", label: AppSetting.blossomServer.title, required: true, placeholder: "https://blossom.example.com")
        ], save: "Add")
        case .registries: ItemForm(title: "Add Registry", fields: [
            ItemForm.Field(name: "domain", label: "Domain", required: true, placeholder: "example.com")
        ], save: "Add")
        default: nil
        }
    }

    var server: OpenspotServer? {
        OpenspotServer.allCases.first { $0.setting == self }
    }

    static func rows(_ values: [AppSetting: String], servers: OpenspotServers = .of()) -> [SettingRow] {
        allCases.compactMap { setting in
            guard values[setting] != nil || setting.server != nil else { return nil }
            return SettingRow(spot: ReservedSetting.appSpot, name: name, key: setting.rawValue, title: setting.title, value: values[setting], kind: setting.kind, section: setting.section, icon: setting.icon, detail: setting.detail, options: setting.options, default: setting.server?.address(in: servers))
        }
    }
}
