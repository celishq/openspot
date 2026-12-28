extension AppSetting {
    static let perSpot: [AppSetting] = [.sound, .soundRepeat]

    static func perSpot(_ key: String) -> AppSetting? {
        perSpot.first { $0.rawValue == key }
    }

    func refusal(of value: String?, in spot: String, by caller: String?) -> String? {
        if caller != nil { return "Only you choose the sound of \(spot). Open its Settings, and choose one under Notifications." }
        guard let value, AppValue(value, of: self) == nil, let rule = AppValue.rule(of: self) else { return nil }
        return "`\(rawValue)` takes \(rule.takes), such as `openspot setting set --spot \(spot) \(rawValue) \(rule.example)`."
    }

    func row(of spot: String, name: String, in config: Config) -> SettingRow {
        let facts = facts
        return SettingRow(
            spot: spot, name: name, key: rawValue, title: facts.title, value: AppValue(config.setting(rawValue, of: spot), of: self)?.text, kind: facts.kind, section: nil,
            icon: facts.icon, detail: facts.detail, options: facts.options, default: config.text(of: self), takes: facts.takes, group: .notifications
        )
    }
}
