import Foundation

struct SettingCalls {
    let places: AppPlaces
    let app: (any RunningApp)?
    let secrets: SecretStore
    let mac: Mac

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
        var flags: [AppSetting: String] = [:]
        for setting in AppSetting.allCases {
            flags[setting] = await setting.toggle?.isOn(mac: mac, app: app).map(String.init)
        }
        let theme = ThemeFolder(config: places.config, builtIn: mac.theme).readInUse()
        let config = places.config.read()
        let registries = places.registries(in: config).added.joined(separator: "\n")
        let stores = places.stores(in: config).added.map(\.text).joined(separator: "\n")
        return flags.merging([.theme: theme, .registries: registries, .stores: stores]) { flag, _ in flag }
    }

    func rows(of scripts: [Spot], in config: Config, flags: [AppSetting: String]?) throws -> [SettingRow] {
        let app = flags.map { Self.appRows(config, flags: $0) } ?? []
        guard !scripts.isEmpty else { return app }
        let kept = try secrets.read()
        return app + scripts.compactMap(\.rows).flatMap { $0.rows(in: config, secrets: kept[$0.spot] ?? [:]) }
    }

    static func appRows(_ config: Config, flags: [AppSetting: String]) -> [SettingRow] {
        let servers = Dictionary(uniqueKeysWithValues: OpenspotServer.allCases.compactMap { server in config.address(of: server).map { (server.setting, $0) } })
        return AppSetting.rows(flags.merging(servers) { flag, _ in flag }.merging([
            .panelKey: (config.panelKey ?? .standard).text,
            .fixKey: (config.fixKey ?? .fix).text,
            .restore: config.restoreWithin,
            .undo: config.undoWithin
        ]) { flag, _ in flag })
    }
}
