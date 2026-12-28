import Foundation

public enum Fix: Equatable, Sendable {
    case url(URL)
    case settings(SettingsPlace)
    case schedule(String)
    case join(String, String)
    case allow(String, SpotUse)
    case unhide(SearchRow)
    case failures(String)
    case turnOn([String])
    case wait

    func sentence(pressing key: Shortcut) -> String {
        switch self {
        case .unhide, .wait: "Press `\(key.label)` or click to undo it."
        case .turnOn: "Press `\(key.label)` or click to turn it on."
        case .join, .allow: "Press `\(key.label)` or click to allow it."
        case .url(let url) where url.isFileURL: "Press `\(key.label)` or click to open it."
        case .failures: "Press `\(key.label)` to see it."
        default: "Press `\(key.label)` to fix it."
        }
    }

    public var title: String {
        switch self {
        case .url(let url) where url.isFileURL: "Open"
        case .url(let url): MacAccess(pane: url).map { "Allow \($0.title)" } ?? "Open \(url.host() ?? url.absoluteString)"
        case .settings: "Open Settings"
        case .schedule: "Allow its schedule"
        case .join, .allow: "Allow"
        case .unhide: "Show in Search"
        case .failures: "Show in Timeline"
        case .turnOn: "Turn On"
        case .wait: "Undo"
        }
    }
}
