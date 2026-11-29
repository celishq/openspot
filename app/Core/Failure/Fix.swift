import Foundation

public enum Fix: Equatable, Sendable {
    case url(URL)
    case settings(SettingsPlace)
    case schedule(String)
    case unhide(HiddenRow)

    func sentence(pressing key: Shortcut) -> String {
        if case .unhide = self { "Press `\(key.label)` to undo it." } else { "Press `\(key.label)` to fix it." }
    }

    public var title: String {
        switch self {
        case .url(let url): MacAccess(pane: url).map { "Allow \($0.title)" } ?? "Open \(url.host() ?? url.absoluteString)"
        case .settings: "Open Settings"
        case .schedule: "Allow its schedule"
        case .unhide: "Show in Search"
        }
    }
}
