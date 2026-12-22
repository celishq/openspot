import Foundation

public enum Fix: Equatable, Sendable {
    case url(URL)
    case settings(SettingsPlace)
    case schedule(String)
    case unhide(HiddenRow)
    case failures(String)
    case turnOn([String])
    case wait

    func sentence(pressing key: Shortcut) -> String {
        switch self {
        case .unhide, .wait: "Press `\(key.label)` or click to undo it."
        case .turnOn: "Press `\(key.label)` or click to turn it on."
        case .failures: "Press `\(key.label)` to see it."
        default: "Press `\(key.label)` to fix it."
        }
    }

    public var title: String {
        switch self {
        case .url(let url): MacAccess(pane: url).map { "Allow \($0.title)" } ?? "Open \(url.host() ?? url.absoluteString)"
        case .settings: "Open Settings"
        case .schedule: "Allow its schedule"
        case .unhide: "Show in Search"
        case .failures: "Show in Timeline"
        case .turnOn: "Turn On"
        case .wait: "Undo"
        }
    }
}
