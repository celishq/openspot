import Foundation

public enum HubIcon: Equatable, Sendable {
    case page(SettingsPage.Section)
    case spot(Spot)
    case setting(FoundSetting)
}
