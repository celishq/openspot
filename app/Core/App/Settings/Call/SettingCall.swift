import Foundation

public enum SettingCall: NounCall {
    case get(spot: String, key: String)
    case set(spot: String, key: String, value: String?)
    case remove(spot: String, key: String)
    case list(spot: String?, form: PrintForm)
    case change(spot: String, key: String)
    case place(spot: String, place: SpotPlace, isOn: Bool?)
    case key(spot: String, act: GlobalKey.Act, key: String?)
    case panelShortcut(spot: String, key: String?)
    case appKey(name: String, key: String?)
    case turn(AppSwitch, isOn: Bool)
    case theme(String)
    case app(AppValue)
    case alias(spot: String, word: String?)

    static let noun = CommandNoun("setting", verbs: [
        CommandVerb("get", "[--spot <id>] <key>") { words in
            pair(words, sets: false) { spot, key, _ in
                guard key != SpotPlace.panel.key else { return CallFault.refused("`panel` is no setting. To see which spots are on the panel, run `openspot panel list`.") }
                return Self.get(spot: spot, key: key)
            }
        },
        CommandVerb(
            "set", "[--spot <id>] <key> [value]") { words in
            pair(words, sets: true) { spot, key, value in reserved(spot, key, value, isInShow: words.isInShow) ?? Self.set(spot: spot, key: key, value: value) }
        },
        CommandVerb(
            "remove", "[--spot <id>] <key>",
            rule: CallRule(use: .spots, used: "removed a setting", inShow: .changes("removes a setting"), onlyPerson: "cannot remove a setting. Only you can, in Settings or with `openspot setting remove` in Terminal.")
        ) { words in
            pair(words, sets: false) { spot, key, _ in removedKey(spot, key) ?? Self.remove(spot: spot, key: key) }
        },
        CommandVerb(
            "list", "[--spot <id>] [--json]",
            rule: CallRule(use: .spots, used: "read the settings of each spot")
        ) { words in
            words.form.map { Self.list(spot: words.fit?.value(CallWords.spotWord), form: $0) }
        },
        CommandVerb("change", "[--spot <id>] <key>", rule: CallRule(inShow: .changes("opens a form"), flags: .needsApp)) { words in
            pair(words, sets: false) { spot, key, _ in Self.change(spot: spot, key: key) }
        }
    ], loose: { verb, rest, caller in
        guard rest.first == CallWords.spotWord, rest.count > 1 else { return nil }
        let call: SettingCall = verb.words == ["get"] ? .get(spot: rest[1], key: "") : .set(spot: rest[1], key: "", value: nil)
        return call.rule(verb.rule, spot: caller)
    })

    private static func pair(_ words: CallWords, sets: Bool, _ call: (String, String, String?) -> any NounCall) -> (any NounCall)? {
        var rest = words.rest
        var spot = words.spot
        if rest.first == CallWords.spotWord {
            guard rest.count > 1 else { return nil }
            spot = rest[1]
            rest.removeFirst(2)
        }
        guard let key = rest.first, !key.isEmpty, !key.hasPrefix("-"), rest.count <= (sets ? 2 : 1) else { return nil }
        guard let spot else { return CallFault.refused("`openspot setting` needs a spot. Run it from a spot, or name one with `--spot <id>`.") }
        return call(spot, key, rest.dropFirst().first)
    }

    static func setting(_ spot: String, _ key: String, to value: String?) -> any NounCall {
        reserved(spot, key, value, isInShow: false) ?? Self.set(spot: spot, key: key, value: value)
    }

    static func removing(_ spot: String, _ key: String) -> SettingCall {
        removedKey(spot, key) ?? .remove(spot: spot, key: key)
    }

    private static func removedKey(_ spot: String, _ key: String) -> SettingCall? {
        if spot == ReservedSetting.appSpot, AppSetting(rawValue: key)?.isKey == true { return .appKey(name: key, key: nil) }
        if key == ReservedSetting.panelShortcut { return .panelShortcut(spot: spot, key: nil) }
        if key == ReservedSetting.alias { return .alias(spot: spot, word: nil) }
        if let place = SpotPlace(key: key), place.isSetting { return .place(spot: spot, place: place, isOn: nil) }
        return GlobalKey.Act(setting: key).map { .key(spot: spot, act: $0, key: nil) }
    }

    private static func reserved(_ spot: String, _ key: String, _ value: String?, isInShow: Bool) -> (any NounCall)? {
        let flag = value.flatMap { ["true": true, "false": false][$0] }
        let app = spot == ReservedSetting.appSpot ? AppSetting(rawValue: key) : nil
        let name = "setting set \(app == nil ? "" : "--spot \(spot) ")\(key)"
        func on(_ act: String, _ call: (Bool) -> SettingCall) -> any NounCall {
            guard let flag else { return CallFault.refused("`\(key)` takes `true` or `false`, such as `openspot setting set --spot \(spot) \(key) true`.") }
            return changing(call(flag), act)
        }
        func changing(_ call: SettingCall, _ act: String) -> any NounCall {
            guard isInShow, let refusal = CallRule(inShow: .changes(act)).refusal(of: name) else { return call }
            return CallFault.refused(refusal)
        }
        switch app {
        case .theme:
            guard let value else { return CallFault.refused("`theme` needs the name of a theme, such as `openspot setting set --spot openspot theme Openspot`.") }
            return changing(.theme(value), "changes the theme")
        case .panelKey, .fixKey:
            guard let value else { return CallFault.refused("`\(key)` needs a key, such as `openspot setting set --spot openspot \(key) ctrl+space`.") }
            return changing(.appKey(name: key, key: value), "sets a key of your Mac")
        default: break
        }
        if let app, let rule = AppValue.rule(of: app) {
            guard let set = AppValue(value, of: app) else {
                return CallFault.refused("`\(key)` takes \(rule.takes), such as `openspot setting set --spot openspot \(key) \(rule.example)`.")
            }
            return changing(.app(set), set.act)
        }
        if let toggle = app?.toggle { return on(toggle.act) { .turn(toggle, isOn: $0) } }
        if let place = SpotPlace(key: key), place.isSetting, !place.onlyHides {
            return on("changes \(place.change)") { .place(spot: spot, place: place, isOn: $0) }
        }
        if let place = SpotPlace(key: key), place.onlyHides {
            guard let flag else { return CallFault.refused("`\(key)` takes `true` or `false`, such as `openspot setting set --spot \(spot) \(key) false`.") }
            return SettingCall.place(spot: spot, place: place, isOn: flag)
        }
        switch key {
        case SpotPlace.panel.key:
            return CallFault.refused("`panel` is no setting. To put a spot on the panel, run `openspot panel top \(spot)`. To take it off, run `openspot panel off \(spot)`.")
        case ReservedSetting.panelShortcut:
            return changing(.panelShortcut(spot: spot, key: value), "sets a key of the panel")
        case ReservedSetting.alias:
            return changing(.alias(spot: spot, word: value), "changes an alias")
        case let key where GlobalKey.Act(setting: key) != nil:
            return changing(.key(spot: spot, act: GlobalKey.Act(setting: key) ?? .float, key: value), "sets a key of your Mac")
        default: return nil
        }
    }

    var reached: ReachedSpots {
        switch self {
        case .get(let spot, _), .set(let spot, _, _), .remove(let spot, _), .list(let spot?, _), .change(let spot, _), .place(let spot, _, _), .key(let spot, _, _), .panelShortcut(let spot, _), .alias(let spot, _): .one(spot)
        case .list(nil, _): .every
        case .appKey, .turn, .theme, .app: .none
        }
    }

    func rule(_ rule: CallRule, spot caller: String?) -> CallRule {
        func other(_ spot: String) -> Bool {
            caller.map { !SpotID(spot).isSameFolder(as: SpotID($0)) } ?? true
        }
        return switch self {
        case .get(let spot, _) where other(spot): CallRule(use: .spots, used: "read a setting of another spot")
        case .list(let spot?, _) where !other(spot): CallRule()
        case .place(let spot, let place, _) where place.onlyHides && !other(spot): rule
        case .place(let spot, let place, _) where place.onlyHides && other(spot): CallRule(use: .spots, used: "changed a setting of another spot", inShow: rule.inShow)
        case .set(let spot, _, _) where other(spot), .change(let spot, _) where other(spot): CallRule(use: .spots, used: "changed a setting of another spot", inShow: rule.inShow)
        case .place(_, _, nil): rule
        case .place(_, let place, _): CallRule(use: .app, used: "changed \(place.change)")
        case .key, .panelShortcut, .appKey: CallRule(use: .app, used: "changed a key")
        case .turn(let toggle, _): CallRule(use: .app, used: toggle.used)
        case .alias: CallRule(use: .app, used: "changed an alias")
        case .theme: CallRule(use: .app, used: "switched the theme")
        case .app(let value): value.used.map { CallRule(use: .app, used: $0) } ?? rule
        default: rule
        }
    }
}
