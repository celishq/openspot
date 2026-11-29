import Foundation

public enum Fix: Equatable, Sendable {
    case url(URL)
    case settings(SettingsPlace)
    case schedule(String)

    public var title: String {
        switch self {
        case .url(let url): MacAccess(pane: url).map { "Allow \($0.title)" } ?? "Open \(url.host() ?? url.absoluteString)"
        case .settings: "Open Settings"
        case .schedule: "Allow its schedule"
        }
    }
}
