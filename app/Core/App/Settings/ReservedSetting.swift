import Foundation

enum ReservedSetting {
    static let appSpot = "openspot"
    static let icon = "icon"
    static let panelShortcut = "panel-shortcut"
    static let enabled = "enabled"
    static let alias = "alias"
    static let desktopFront = "desktop-front"
    static let hiddenAttachment = "false"
    static let choiceKeys = Set(SpotChoices.switches.map(\.key))
    private static let loadedKeys: Set<String> = [icon, enabled, SpotPlace.attachment.key, SpotPlace.menu.key]
    private static let spotKeys: Set<String> = choiceKeys.union(SpotPlace.allCases.map(\.key) + [icon, panelShortcut, enabled, alias, desktopFront])
    static let appKeys = Set(AppSetting.allCases.filter(\.isReserved).map(\.rawValue))

    static func change(of key: String, in spot: String, by caller: String?) -> ConfigChange {
        loadedKeys.contains(key) ? .spots([spot]) : .value(spot: spot, caller: caller)
    }

    static func isReserved(_ key: String) -> Bool {
        spotKeys.contains(key) || appKeys.contains(key) || ReservedWord.settings.contains(key) || ReservedWord.isReserved(key) || GlobalKey.Act(setting: key) != nil
    }
}
