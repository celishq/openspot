import Foundation

extension SettingCall {
    private static func needed(by spot: String, in scripts: [Spot], config: Config) -> [Spot] {
        let byID = Dictionary(scripts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return [byID[spot]].compactMap { $0 }.reaching { $0.bindings.compactMap { byID[$0.spot] }.filter { !config.setup.isOn($0) } }
    }

    private static func isOn(_ place: SpotPlace, of id: String, in config: Config, places: AppPlaces) throws -> Bool? {
        guard let spot = try places.spots.scan().scripts.first(where: { $0.id == id }) else { return nil }
        let isChosen = config.arrangement.isOn(place, of: id, over: places.readDefaultConfig().arrangement, unchosen: place == .menuBar ? spot.startsInMenuBar : nil)
        return spot.offers(place) && isChosen == true
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app, secrets, caller) = (context.places, context.app, context.secrets, context.spot)
        return switch self {
        case .get(let spot, let key):
            CommandAnswer.work { [own = context.caller?.id] in
                let config = places.config.read()
                if let act = GlobalKey.Act(setting: key) {
                    return config.keys.first { $0.spot == spot && $0.act == act }.map { $0.trigger.text + "\n" } ?? ""
                }
                if key == ReservedSetting.panelShortcut { return config.arrangement.key(of: spot).map { $0.text + "\n" } ?? "" }
                if key == ReservedSetting.alias { return config.search.alias(of: spot).map { $0.word + "\n" } ?? "" }
                if let place = SpotPlace(key: key) { return try Self.isOn(place, of: spot, in: config, places: places).map { "\($0)\n" } ?? "" }
                if let secret = try secrets.read()[spot]?[key] { return (own == spot ? secret : FieldValues.hidden) + "\n" }
                return config.setting(key, of: spot).map { $0 + "\n" } ?? ""
            }
        case .set(let spot, let key, let value):
            CommandAnswer.work {
                if try secrets.read()[spot]?[key] != nil { throw SpotError.failed(1, Manifest.Setting.secretRefusal(key, of: spot)) }
                let setting = try? places.spots.scan().scripts.first { $0.id == spot }?.settings.first { $0.id == key }
                if let refusal = setting?.refusal(settingIn: spot, by: context) { throw SpotError.failed(1, refusal) }
                if let value, let fault = setting?.fault(settingTo: value) { throw SpotError.failed(1, "Openspot cannot keep that value of \(spot): \(fault).") }
                if key == ReservedSetting.icon, let refusal = context.caller?.iconRefusal(value) { throw SpotError.failed(1, refusal) }
                let scan = key == ReservedSetting.enabled && value == "true" ? try places.spots.scan() : ScanResult(files: [], refused: [])
                let scripts = scan.scripts
                let suggested = scripts.first { $0.id == spot }?.floatKey.flatMap { places.readTakenKeys(in: scan).keys(at: $0).isEmpty ? $0 : nil }
                let config = try places.config.change { config in
                    config.set(setting: key, of: spot, to: value)
                    if let suggested, !config.keys.contains(where: { $0.trigger == suggested || ($0.spot == spot && $0.act == .float) }) {
                        config.assign(suggested, to: spot, act: .float)
                    }
                }
                await app?.configChanged(ReservedSetting.change(of: key, in: spot, by: caller), to: config)
                let needed = Self.needed(by: spot, in: scripts, config: places.config.read())
                if !needed.isEmpty { await app?.offer(needed, of: spot) }
                return ""
            }
        case .remove(let spot, let key):
            CommandAnswer.work {
                if try secrets.read()[spot]?[key] != nil { try secrets.keep(nil, key: key, of: spot) }
                let config = try places.config.change { $0.set(setting: key, of: spot, to: nil) }
                await app?.configChanged(ReservedSetting.change(of: key, in: spot, by: caller), to: config)
                return ""
            }
        case .list(let spot, let form):
            CommandAnswer.work { [calls = SettingCalls(places: places, app: app, secrets: secrets, mac: context.mac)] in try form.text(of: try await calls.rows(of: spot)) }
        case .change(let spot, let key):
            if let app {
                CommandAnswer.work {
                    guard await app.changeSetting(key, of: spot) else { throw SpotError.failed(1, "Openspot cannot find \(spot). Run `openspot spot list` to see each one.") }
                    return ""
                }
            } else {
                CommandAnswer.notRunning("setting change \(key)")
            }
        case .place(let spot, let place, let isOn):
            CommandAnswer.work {
                if isOn == true, let refusal = try places.spots.scan().scripts.first(where: { $0.id == spot })?.refusal(of: place) { throw SpotError.failed(1, refusal) }
                if let isOn, [.search, .searchItems].contains(place), let app {
                    _ = try await app.changeSearch(.turn(spot, place: place, isOn: isOn))
                    return ""
                }
                let config = try places.config.change { $0.arrangement.set(place, isOn: isOn, of: spot) }
                await app?.configChanged(.spots([spot]), to: config)
                return ""
            }
        case .key(let spot, let act, let key):
            CommandAnswer.work {
                let trigger = try key.map { key in
                    guard let trigger = Trigger(text: key) else { throw SpotError.failed(1, "Openspot cannot use `\(key)`. Hold cmd, ctrl or option with a letter, a digit, a sign, an arrow, space, return or tab, or use shake.") }
                    return trigger
                }
                let config = try places.config.change { $0.assign(trigger, to: spot, act: act) }
                await app?.configChanged(.keys, to: config)
                return ""
            }
        case .panelShortcut(let spot, let key):
            CommandAnswer.work {
                if let key {
                    let name = try places.spots.scan().scripts.first { $0.id == spot }?.name ?? spot
                    if let refusal = KeyMeaning.refusal(of: key, for: name) { throw SpotError.failed(1, "\(refusal).") }
                }
                let config = try places.config.change { $0.arrangement.set(key: key.flatMap(ActionKey.init(text:)), of: spot) }
                await app?.configChanged(.spots([spot]), to: config)
                return ""
            }
        case .appKey(let name, let key):
            CommandAnswer.work {
                let shortcut = try key.map { key in
                    guard let shortcut = Shortcut(text: key) else { throw SpotError.failed(1, "Openspot cannot use `\(key)`. Hold cmd, ctrl or option with a letter, a digit, a sign, an arrow, space, return or tab.") }
                    return shortcut
                }
                let config = try places.config.change { $0.set(shortcut, for: name) }
                await app?.configChanged(.keys, to: config)
                return ""
            }
        case .turn(let toggle, let isOn):
            if toggle.needsApp, app == nil {
                CommandAnswer.notRunning("setting set --spot openspot \(toggle.rawValue)")
            } else {
                CommandAnswer.work { [mac = context.mac] in
                    try await toggle.turn(isOn, mac: mac, places: places, app: app)
                    return ""
                }
            }
        case .alias(let spot, let word):
            if let app {
                CommandAnswer.work {
                    if let word, !word.isEmpty {
                        _ = try await app.add(alias: word, to: spot, run: nil)
                    } else if let kept = places.config.read().search.alias(of: spot) {
                        _ = try await app.remove(alias: kept.word)
                    }
                    return ""
                }
            } else {
                CommandAnswer.notRunning("setting set --spot \(spot) alias")
            }
        case .theme(let name): ThemeCall.use(name).work(in: context)
        case .registries(let domains): CommandAnswer.work {
            let config = try places.config.change { $0.set(registries: domains) }
            await app?.configChanged(.app, to: config)
            return ""
        }
        case .stores(let stores): CommandAnswer.work {
            let config = try places.config.change { $0.set(stores: stores) }
            await app?.configChanged(.app, to: config)
            return ""
        }
        case .channelsServer(let address): CommandAnswer.work {
            let config = try places.config.change { $0.set(channelsServer: address) }
            await app?.configChanged(.app, to: config)
            return ""
        }
        case .restore(let name): CommandAnswer.work {
            let config = try places.config.change { $0.set(restoreWithin: name) }
            await app?.configChanged(.app, to: config)
            return ""
        }
        case .undo(let name): CommandAnswer.work {
            let config = try places.config.change { $0.set(undoWithin: name) }
            await app?.configChanged(.app, to: config)
            return ""
        }
        }
    }
}
