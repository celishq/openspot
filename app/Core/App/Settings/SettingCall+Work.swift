import Foundation

extension SettingCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app, secrets, caller) = (context.places, context.app, context.secrets, context.spot)
        return switch self {
        case .get(let spot, let key):
            CommandAnswer.work { [own = context.caller?.id] in
                let config = places.config.read()
                if let act = GlobalKey.Act(setting: key) {
                    return config.keys.first { $0.spot == spot && $0.act == act }.map { $0.trigger.text + "\n" } ?? ""
                }
                if let secret = try secrets.read()[spot]?[key] { return (own == spot ? secret : FieldValues.hidden) + "\n" }
                return config.setting(key, of: spot).map { $0 + "\n" } ?? ""
            }
        case .set(let spot, let key, let value):
            CommandAnswer.work {
                if try secrets.read()[spot]?[key] != nil || Self.isSecret(key, of: spot, in: places) {
                    throw SpotError.failed(1, "Openspot keeps `\(key)` of \(spot) as a secret, so only its own form changes it. Open the Settings of \(spot), and press Return on its row.")
                }
                if caller != nil, Self.isWrites(key, of: spot, in: places) {
                    throw SpotError.failed(1, "Only you choose the folders that \(spot) writes to. Open the Settings of \(spot), and add a folder under its row.")
                }
                let config = try places.config.change { $0.set(setting: key, of: spot, to: value) }
                await app?.configChanged([ReservedSetting.icon, SpotPlace.attachment.key, SpotPlace.menu.key].contains(key) ? .spots([spot]) : .value(spot: spot, caller: caller), to: config)
                return ""
            }
        case .remove(let spot, let key):
            CommandAnswer.work {
                if try secrets.read()[spot]?[key] != nil { try secrets.keep(nil, key: key, of: spot) }
                let config = try places.config.change { $0.set(setting: key, of: spot, to: nil) }
                await app?.configChanged([ReservedSetting.icon, SpotPlace.attachment.key, SpotPlace.menu.key].contains(key) ? .spots([spot]) : .value(spot: spot, caller: caller), to: config)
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
                if isOn, try places.spots.scan().scripts.first(where: { $0.id == spot })?.offers(place) == false {
                    let cause = place.source == .manifest ? "does not name \"\(place.word)\" in its places" : "has no sheet"
                    throw SpotError.failed(1, "\(spot) \(cause), so it cannot \(place.title.prefix(1).lowercased() + place.title.dropFirst()).")
                }
                if [.search, .searchItems].contains(place), let app {
                    _ = await app.changeSearch(.turn(spot, place: place, isOn: isOn))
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
        case .login(let isOn):
            CommandAnswer.work { [mac = context.mac] in
                guard let login = mac.login() else { throw SpotError.failed(1, "This copy of Openspot cannot open at login. Move it to Applications, then try again.") }
                try login.set(isOn)
                return ""
            }
        case .autoUpdate(let isOn):
            if let app {
                CommandAnswer.work {
                    guard let update = await app.update else { throw UpdateCall.unavailable }
                    await update.setAutomatic(isOn)
                    return ""
                }
            } else {
                CommandAnswer.notRunning("setting set --spot openspot auto-update")
            }
        case .link(let isOn):
            CommandAnswer.work { [mac = context.mac] in
                guard let link = mac.link() else { throw SpotError.failed(1, "This copy of Openspot cannot put openspot in Terminal.") }
                try link.set(isOn)
                return ""
            }
        case .slow(let isOn):
            if let app {
                CommandAnswer.work {
                    _ = await app.slowMotion(isOn)
                    return ""
                }
            } else {
                CommandAnswer.notRunning("setting set --spot openspot slow")
            }
        case .theme(let name): ThemeCall.use(name).work(in: context)
        case .registries(let domains): CommandAnswer.work {
            let config = try places.config.change { $0.set(registries: domains) }
            await app?.configChanged(.value(spot: ReservedSetting.appSpot, caller: nil), to: config)
            return ""
        }
        case .stores(let stores): CommandAnswer.work {
            let config = try places.config.change { $0.set(stores: stores) }
            await app?.configChanged(.value(spot: ReservedSetting.appSpot, caller: nil), to: config)
            return ""
        }
        case .restore(let name): CommandAnswer.work {
            let config = try places.config.change { $0.set(restoreWithin: name) }
            await app?.configChanged(.value(spot: ReservedSetting.appSpot, caller: nil), to: config)
            return ""
        }
        case .undo(let name): CommandAnswer.work {
            let config = try places.config.change { $0.set(undoWithin: name) }
            await app?.configChanged(.value(spot: ReservedSetting.appSpot, caller: nil), to: config)
            return ""
        }
        }
    }

    private static func isSecret(_ key: String, of spot: String, in places: AppPlaces) -> Bool {
        let script = try? places.spots.scan().scripts.first { $0.id == spot }
        return script?.settings.contains { $0.id == key && $0.isSecret } == true
    }

    private static func isWrites(_ key: String, of spot: String, in places: AppPlaces) -> Bool {
        let script = try? places.spots.scan().scripts.first { $0.id == spot }
        return script?.settings.contains { $0.id == key && $0.writes } == true
    }
}
