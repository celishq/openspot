import Foundation

public struct SpotRows: Equatable, Sendable {
    struct Key: Equatable, Sendable {
        let act: GlobalKey.Act
        let title: String
        let icon: String
        var isChangeable = false
        var takesTurns = false
    }

    static let valueIcon = "slider.horizontal.3"

    public let spot: String
    let fields: [Manifest.Setting]
    let places: [SpotPlace]
    let keys: [Key]
    let defaults: SpotChoices
    let name: String
    var hasCard = true
    var chosen: Set<String> = []
    var shipsOff: Bool?
    var startsInMenuBar = false
    var takesAlias = false
    var takesSound = false
    var folder: URL?

    private func kept(in config: Config) -> [KeptSetting] {
        config.settings.filter { value in
            value.spot == spot && !ReservedSetting.isReserved(value.key) && !(takesSound && SoundSetting(rawValue: value.key) != nil) && Manifest.Setting.isKey(value.key) && !fields.contains { $0.id == value.key }
        }
    }

    func rows(in config: Config, secrets: [String: String]) -> [SettingRow] {
        func row(_ key: String, _ title: String, _ value: String?, _ kind: SettingRow.Kind, _ icon: String) -> SettingRow {
            SettingRow(spot: spot, name: name, key: key, title: title, value: value, kind: kind, section: nil, icon: icon)
        }
        let keyRows = self.keys.compactMap { key -> SettingRow? in
            let trigger = config.keys.first { $0.spot == spot && $0.act == key.act }?.trigger.text
            guard hasCard || key.act != .open || trigger != nil else { return nil }
            return SettingRow(
                spot: spot, name: name, key: key.act.setting, title: key.title, value: trigger,
                kind: .key, section: nil, icon: key.icon, isChangeable: key.isChangeable, takesTurns: key.takesTurns, group: key.isChangeable ? .action : .shortcut
            )
        }
        let fieldRows = self.fields.map { field in
            field.isSecret
                ? row(field.id, field.title, secrets[field.id].map { _ in SettingRow.secretValue }, .secret, field.icon ?? Self.valueIcon)
                : SettingRow(
                    spot: spot, name: name, key: field.id, title: field.title, value: config.setting(field.id, of: spot).flatMap { $0.isEmpty && field.defaultValue == nil ? nil : $0 }, kind: chosen.contains(field.id) && field.options.isEmpty && field.parameter.type.kind == .text ? .form : Self.kind(of: field),
                    section: nil, icon: field.icon ?? Self.valueIcon, detail: detail(of: field), options: field.options, default: field.defaultValue, takes: field.parameter.takes, pictures: field.parameter.pictures.flatMap { folder?.appendingPathComponent($0, isDirectory: true).path }, group: field.writes ? .reach : .own, isReadOnly: field.parameter.isReadOnly
                )
        }
        let keptRows = kept(in: config).map { row($0.key, Manifest.Setting(id: $0.key).title, $0.value, ["true", "false"].contains($0.value) ? .toggle : .text, Self.valueIcon) }
        let placeRows = places.map { place in
            let isOn = { (choices: SpotChoices) in String(choices.isOn(place, of: spot, over: defaults, unchosen: place == .menuBar ? startsInMenuBar : nil) == true) }
            return SettingRow(spot: spot, name: name, key: place.key, title: place.title, value: isOn(config.arrangement), kind: .toggle, section: nil, icon: place.icon, default: isOn(SpotChoices()), group: .place(place))
        }
        let panelRows = config.arrangement.key(of: spot, over: defaults).map { key in
            [SettingRow(spot: spot, name: name, key: ReservedSetting.panelShortcut, title: "Open in the panel", value: key.text, kind: .key, section: nil, icon: self.keys.first { $0.act == .open }?.icon ?? Self.valueIcon, default: defaults.key(of: spot)?.text, group: .shortcut)]
        } ?? []
        let chosenUse = config.setting(ReservedSetting.enabled, of: spot)
        let enabledRows = shipsOff.flatMap { $0 || chosenUse != nil ? $0 : nil }.map { shipsOff in
            [SettingRow(spot: spot, name: name, key: ReservedSetting.enabled, title: "Use \(name)", value: chosenUse ?? String(!shipsOff), kind: .toggle, section: nil, icon: "power", default: String(!shipsOff), group: .use)]
        } ?? []
        let aliasRows = takesAlias ? [SettingRow(spot: spot, name: name, key: ReservedSetting.alias, title: "Alias", value: config.search.alias(of: spot)?.word, kind: .field, section: nil, icon: "character.cursor.ibeam", group: .alias)] : []
        let soundRows = takesSound ? SoundSetting.allCases.map { $0.row(of: spot, name: name, in: config) } : []
        return enabledRows + fieldRows + keptRows + soundRows + keyRows + panelRows + placeRows + aliasRows
    }

    private func detail(of field: Manifest.Setting) -> String? {
        guard field.writes else { return field.parameter.detail }
        return [field.parameter.detail, "\(name) reads and changes only these folders, and can move files to the Trash."].compactMap { $0 }.joined(separator: " ")
    }

    private static func kind(of field: Manifest.Setting) -> SettingRow.Kind {
        if field.parameter.type == ValueType.items { return .items }
        if field.parameter.type == ValueType.channels { return .channels }
        if !field.options.isEmpty || field.parameter.type.kind == .choice { return .choice }
        if field.parameter.type == ValueType(.file, isList: true) { return .files }
        if field.parameter.type.isList { return .list }
        if field.parameter.type.kind == .file { return .file }
        return field.parameter.type.kind == .bool ? .toggle : .field
    }
}
