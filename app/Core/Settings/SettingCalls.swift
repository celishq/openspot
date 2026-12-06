import Foundation

struct SettingCalls {
    let places: AppPlaces
    let caller: String?
    let app: (any RunningApp)?
    let secrets: SecretStore
    var channel: String?
    let mac: Mac

    func get(_ key: String, of spot: String) -> CommandAPI.Work {
        CommandAnswer.work { [places, secrets, channel] in
            let config = places.config.read()
            if let act = GlobalKey.Act(setting: key) {
                return config.keys.first { $0.spot == spot && $0.act == act }.map { $0.trigger.text + "\n" } ?? ""
            }
            if let secret = try secrets.read()[spot]?[key] { return (channel == spot ? secret : FieldValues.hidden) + "\n" }
            return config.setting(key, of: spot).map { $0 + "\n" } ?? ""
        }
    }

    func set(_ key: String, of spot: String, to value: String?) -> CommandAPI.Work {
        CommandAnswer.work { [places, caller, app, secrets] in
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
    }

    func remove(_ key: String, of spot: String) -> CommandAPI.Work {
        CommandAnswer.work { [places, caller, app, secrets] in
            if try secrets.read()[spot]?[key] != nil { try secrets.keep(nil, key: key, of: spot) }
            let config = try places.config.change { $0.set(setting: key, of: spot, to: nil) }
            await app?.configChanged([ReservedSetting.icon, SpotPlace.attachment.key, SpotPlace.menu.key].contains(key) ? .spots([spot]) : .value(spot: spot, caller: caller), to: config)
            return ""
        }
    }

    func list(of spot: String?, _ form: PrintForm) -> CommandAPI.Work {
        CommandAnswer.work { [self] in try form.text(of: try await rows(of: spot)) }
    }

    func rows(of spot: String?) async throws -> [SettingRow] {
        let config = places.config.read()
        return try await rows(of: spot, config: config, scan: spot == ReservedSetting.appSpot ? ScanResult(files: [], refused: []) : places.spots.scan())
    }

    func rows(of spot: String?, config: Config, scan: ScanResult) async throws -> [SettingRow] {
        let isApp = spot == ReservedSetting.appSpot
        let flags = spot == nil || isApp ? await readFlags() : nil
        var found: [Spot] = []
        if !isApp {
            var scan = scan
            scan.addSettings(in: places.config, read: config, defaults: places.readDefaultConfig().arrangement)
            found = scan.scripts.filter { spot == nil || $0.id == spot }
            if let spot, found.compactMap(\.rows).isEmpty { throw SpotError.failed(1, "Openspot cannot find \(spot). Run `openspot spot list` to see each one.") }
        }
        return try rows(of: found, in: config, flags: flags)
    }

    func readFlags() async -> [AppSetting: String] {
        let flags: [AppSetting: Bool?] = [.slow: await app?.slowMotion(nil) ?? nil, .login: mac.login()?.isOn(), .link: mac.link()?.isOn]
        let theme = ThemeFolder(config: places.config, builtIn: mac.theme).readInUse()
        let registries = (places.config.read().registries ?? places.standardRegistries).joined(separator: ", ")
        return flags.compactMapValues { $0.map(String.init) }.merging([.theme: theme, .registries: registries]) { flag, _ in flag }
    }

    func rows(of scripts: [Spot], in config: Config, flags: [AppSetting: String]?) throws -> [SettingRow] {
        let app = flags.map { Self.appRows(config, flags: $0) } ?? []
        guard !scripts.isEmpty else { return app }
        let kept = try secrets.read()
        return app + scripts.compactMap(\.rows).flatMap { $0.rows(in: config, secrets: kept[$0.spot] ?? [:]) }
    }

    private static func appRows(_ config: Config, flags: [AppSetting: String]) -> [SettingRow] {
        AppSetting.rows(flags.merging([
            .panelKey: (config.panelKey ?? .standard).text,
            .fixKey: (config.fixKey ?? .fix).text,
            .restore: config.restoreWithin,
            .undo: config.undoWithin
        ]) { flag, _ in flag })
    }

    func place(_ place: SpotPlace, of spot: String, _ isOn: Bool) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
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
    }

    private static func isSecret(_ key: String, of spot: String, in places: AppPlaces) -> Bool {
        let script = try? places.spots.scan().scripts.first { $0.id == spot }
        return script?.settings.contains { $0.id == key && $0.isSecret } == true
    }

    private static func isWrites(_ key: String, of spot: String, in places: AppPlaces) -> Bool {
        let script = try? places.spots.scan().scripts.first { $0.id == spot }
        return script?.settings.contains { $0.id == key && $0.writes } == true
    }

    func change(_ key: String, of spot: String) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning("setting change \(key)") }
        return CommandAnswer.work {
            guard await app.changeSetting(key, of: spot) else { throw SpotError.failed(1, "Openspot cannot find \(spot). Run `openspot spot list` to see each one.") }
            return ""
        }
    }
}
