import Foundation

enum AppSetting: String, CaseIterable {
    case panelKey = "panel-key", fixKey = "fix-key", login, autoUpdate = "auto-update", restore = "restore-within", undo = "undo-within", sound, soundRepeat = "sound-repeat", slow, link, agentAccess = "agent-access", theme, registries, stores, channelsServer = "channels-server"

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
        self != .theme && !Self.perSpot.contains(self)
    }

    static func rows(_ values: [AppSetting: String]) -> [SettingRow] {
        allCases.compactMap { setting in
            let facts = setting.facts
            return values[setting].map {
                SettingRow(spot: ReservedSetting.appSpot, name: name, key: setting.rawValue, title: facts.title, value: $0, kind: facts.kind, section: facts.section, icon: facts.icon, detail: facts.detail, options: facts.options, takes: facts.takes, group: facts.group)
            }
        }
    }
}
