import Foundation

public struct Setup: Equatable, Sendable {
    static let tables: Set<String> = ["spots", "keys", "settings", KeptAction.table, Wallpaper.table]

    public var arrangement = SpotChoices()
    public var keys: [GlobalKey] = []
    public internal(set) var settings: [KeptSetting] = []
    public internal(set) var actions: [KeptAction] = []
    public internal(set) var theme: String?
    public internal(set) var wallpapers: [Wallpaper] = []
    var columns: Int?
    var unread: [ConfigDocument.Table] = []

    public init() {}

    public var panel: PanelLayout {
        columns.map { PanelLayout(columns: $0) } ?? PanelLayout()
    }

    var sent: Setup {
        var sent = Setup()
        sent.arrangement = arrangement
        sent.arrangement.forgetDesktopPlaces()
        sent.arrangement.forgetUnread()
        sent.keys = keys
        sent.settings = settings.filter { $0.key == ReservedSetting.enabled }
        sent.theme = theme
        sent.columns = panel.columns
        return sent
    }

    public func setting(_ key: String, of spot: String) -> String? {
        settings.first { $0.spot == spot && $0.key == key }?.value
    }

    mutating func set(setting key: String, of spot: String, to value: String?) {
        let new = value.map { KeptSetting(spot: spot, key: key, value: $0) }
        if let place = settings.firstIndex(where: { $0.spot == spot && $0.key == key }) {
            settings.removeAll { $0.spot == spot && $0.key == key }
            if let new { settings.insert(new, at: place) }
        } else if let new {
            settings.append(new)
        }
    }

    mutating func keep(_ shown: [Wallpaper]) {
        let displays = Set(shown.map(\.display))
        wallpapers = wallpapers.filter { !displays.contains($0.display) } + shown.filter { $0.picture != nil }
    }

    mutating func share(settingsOf spot: String, with other: Setup) {
        settings = settings.filter { $0.spot != spot } + other.settings.filter { $0.spot == spot }
    }

    func isOn(_ spot: Spot) -> Bool {
        spot.isOn(by: setting(ReservedSetting.enabled, of: spot.id))
    }

    func missing(from installed: Set<String>) -> [String] {
        arrangement.choices.filter { $0.isOnPanel == true && !installed.contains($0.id) && setting(ReservedSetting.enabled, of: $0.id) != "false" }.map(\.id)
    }

    mutating func forget(where isGone: (String) -> Bool) {
        arrangement.forget(where: isGone)
        keys.removeAll { isGone($0.spot) }
        settings.removeAll { isGone($0.spot) }
    }

    mutating func rename(spot old: String, to new: String) {
        arrangement.rename(old, to: new)
        keys = keys.map { $0.spot == old ? GlobalKey(spot: new, act: $0.act, trigger: $0.trigger) : $0 }
        settings = settings.map { $0.spot == old ? KeptSetting(spot: new, key: $0.key, value: $0.value) : $0 }
    }
}
