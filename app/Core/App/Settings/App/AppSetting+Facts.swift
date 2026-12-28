import Foundation

extension AppSetting {
    struct Facts {
        let title: String
        var detail: String?
        let icon: String
        let kind: SettingRow.Kind
        let section: SettingsPage.Section
        var group = SettingRow.Group.titled(nil)
        var options: [String] = []
        var takes: [String] = []
    }

    var facts: Facts {
        switch self {
        case .panelKey: Facts(
            title: "Open Openspot",
            icon: "keyboard", kind: .key, section: .keyboard
        )
        case .fixKey: Facts(
            title: "Open a fix",
            icon: "wrench.and.screwdriver", kind: .key, section: .keyboard
        )
        case .login: Facts(
            title: "Open at login",
            icon: "power", kind: .toggle, section: .general
        )
        case .autoUpdate: Facts(
            title: "Update automatically",
            detail: "If this is off, Openspot only tells you about a new version",
            icon: "arrow.triangle.2.circlepath", kind: .toggle, section: .general
        )
        case .restore: Facts(
            title: "Keep your place",
            detail: "How long Openspot remembers where you were after you click away",
            icon: "arrow.uturn.backward", kind: .choice, section: .general, group: .titled("Time Limits"), options: Config.restoreTimes.map(\.name)
        )
        case .undo: Facts(
            title: "Time to undo",
            detail: "How long you have to undo a deletion",
            icon: "timer", kind: .choice, section: .general, group: .titled("Time Limits"), options: Config.undoTimes.map(\.name)
        )
        case .sound: Facts(
            title: "Sound",
            detail: "Plays with a notification that asks for a sound, such as a timer that ends",
            icon: "speaker.wave.2", kind: .sound, section: .notifications, options: Sound.names, takes: ["audio"]
        )
        case .soundRepeat: Facts(
            title: "Repeat",
            detail: "Until Clicked stops when the notification leaves, or after 5 minutes",
            icon: "repeat", kind: .choice, section: .notifications, options: Chime.Repeat.allCases.map(\.rawValue)
        )
        case .slow: Facts(
            title: "Slow motion",
            detail: "Plays every animation ten times slower",
            icon: "tortoise", kind: .toggle, section: .general
        )
        case .link: Facts(
            title: "Use the openspot command",
            icon: "terminal", kind: .toggle, section: .agents, group: .titled("Terminal")
        )
        case .agentAccess: Facts(
            title: "Let your agents make and change spots",
            detail: "They won’t ask you first, so use only agents you trust",
            icon: "sparkles", kind: .toggle, section: .agents
        )
        case .theme: Facts(
            title: "Theme",
            icon: "paintpalette", kind: .choice, section: .look
        )
        case .registries: Facts(
            title: "Handle registries",
            detail: "Domains that confirm a handle, in order, after the default",
            icon: "checkmark.seal", kind: .list, section: .servers
        )
        case .stores: Facts(
            title: "Stores",
            detail: "A relay lists the spots of a store, and a Blossom server holds their files. The Store shows each store in its own section",
            icon: "storefront", kind: .list, section: .servers
        )
        case .channelsServer: Facts(
            title: "Channels",
            detail: "Where your new channels take messages",
            icon: "tray.and.arrow.down", kind: .field, section: .servers
        )
        }
    }
}
