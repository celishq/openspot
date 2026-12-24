import Foundation

extension Config {
    static let setupSpot = "openspot/setups"

    init(_ setup: Setup, named name: String? = nil) {
        self.init()
        self.setup = setup
        if let name { set(setupName: name) }
    }

    public var arrangement: SpotChoices {
        get { setup.arrangement }
        set { setup.arrangement = newValue }
    }

    public var keys: [GlobalKey] {
        get { sharedKeys + setup.keys }
        set {
            sharedKeys = newValue.filter { $0.spot == Self.setupSpot }
            setup.keys = newValue.filter { $0.spot != Self.setupSpot }
        }
    }

    public internal(set) var settings: [KeptSetting] {
        get { setup.settings }
        set { setup.settings = newValue }
    }

    public internal(set) var actions: [KeptAction] {
        get { setup.actions }
        set { setup.actions = newValue }
    }

    var keepsWallpapers: Bool {
        setting(Wallpaper.setting, of: Self.setupSpot) == "true"
    }

    public var theme: String? {
        setup.theme
    }

    public var panel: PanelLayout {
        setup.panel
    }

    public mutating func set(theme: String) {
        setup.theme = theme
    }

    public mutating func set(columns: Int) {
        setup.columns = columns
    }

    public func setting(_ key: String, of spot: String) -> String? {
        setup.setting(key, of: spot)
    }

    public mutating func set(setting key: String, of spot: String, to value: String?) {
        setup.set(setting: key, of: spot, to: value)
    }

    mutating func take(_ next: Setup, named name: String) {
        let taken = Set(sharedKeys.map(\.trigger))
        setup = next
        setup.keys.removeAll { taken.contains($0.trigger) }
        set(setupName: name)
    }
}
