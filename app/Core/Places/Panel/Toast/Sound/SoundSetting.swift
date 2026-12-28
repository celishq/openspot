enum SoundSetting: String, CaseIterable {
    case sound
    case length = "sound-repeat"

    var app: AppSetting {
        switch self {
        case .sound: .sound
        case .length: .soundRepeat
        }
    }

    func value(_ text: String) -> String? {
        switch self {
        case .sound: Sound(text: text)?.text
        case .length: Chime.Repeat(rawValue: text)?.rawValue
        }
    }

    func refusal(of value: String?, in spot: String, by caller: String?) -> String? {
        if caller != nil { return "Only you choose the sound of \(spot). Open its Settings, and choose one under Notifications." }
        guard let value, self.value(value) == nil, let rule = AppValue.rule(of: app) else { return nil }
        return "`\(rawValue)` takes \(rule.takes), such as `openspot setting set --spot \(spot) \(rawValue) \(rule.example)`."
    }

    func standard(in config: Config) -> String {
        switch self {
        case .sound: config.chime.sound.text
        case .length: config.chime.repeats.rawValue
        }
    }

    func row(of spot: String, name: String, in config: Config) -> SettingRow {
        let facts = app.facts
        return SettingRow(
            spot: spot, name: name, key: rawValue, title: facts.title, value: config.setting(rawValue, of: spot).flatMap(value), kind: facts.kind, section: nil,
            icon: facts.icon, detail: facts.detail, options: facts.options, default: standard(in: config), group: .sound
        )
    }
}
