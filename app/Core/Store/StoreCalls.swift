import Foundation

struct StoreCalls {
    let places: AppPlaces
    let app: (any RunningApp)?

    private static func catalog(in places: AppPlaces) -> SpotCatalog {
        let config = places.config.read()
        return SpotCatalog(places: places, config: config, stores: places.foundStores(in: config))
    }

    private struct PrintedFolder: PrintedRecord {
        let store, name: String
        let found, builtin: Bool

        var blocks: [[(String, String?)]] {
            [[("item", store), ("title", name), ("found", String(found)), ("builtin", builtin ? "true" : nil)]]
        }
    }

    func add(_ path: String) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            let source = try await StoreSource.read(path, keptIn: places.config.keptStores, fetch: places.fetch)
            let said = try await source.add(to: places.config, fetch: places.fetch, now: RunClock().now())
            await app?.spotsChanged()
            return said
        }
    }

    func remove(_ path: String) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            let said = try StoreSource.remove(path, from: places.config)
            await app?.spotsChanged()
            return said
        }
    }

    func folders(_ form: PrintForm) -> CommandAPI.Work {
        CommandAnswer.work { [places] in
            let stores = places.foundStores(in: places.config.read())
            return try form.text(of: stores.map { PrintedFolder(store: $0.address, name: $0.name, found: $0.exists(), builtin: $0.isBuiltIn) })
        }
    }

    func list(_ form: PrintForm) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            _ = try places.lock.entries()
            await places.refreshStores(now: RunClock().now())
            if await SpotUpdate(places: places).takeEachWithNoNewPower() { await app?.spotsChanged() }
            return try Self.catalog(in: places).text(form)
        }
    }

    func update(_ id: String?, isConfirmed: Bool) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            await places.refreshStores(now: RunClock().now())
            let said = try await SpotUpdate(places: places).run(id, isConfirmed: isConfirmed)
            await app?.spotsChanged()
            return said
        }
    }

    func revert(_ id: String, isConfirmed: Bool) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            let said = try await SpotUpdate(places: places).revert(id, isConfirmed: isConfirmed)
            await app?.spotsChanged()
            return said
        }
    }

    func get(_ id: String, isConfirmed: Bool, clash: SpotClash?) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            let catalog = Self.catalog(in: places)
            guard let install = try catalog.install(id, in: places) else {
                return "\(catalog.item(id)?.spot.name ?? id) is one of your spots already.\n"
            }
            let said = try await install.run(clash, isConfirmed: isConfirmed)
            await app?.spotsChanged()
            return said
        }
    }

    func open(_ id: String?, search: String?, file: String? = nil) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning(["store open", id].compactMap { $0 }.joined(separator: " ")) }
        return CommandAnswer.work { [places] in
            if let file {
                var isFolder: ObjCBool = false
                let isLink = StoreSource.namesOneSpot(file)
                guard isLink || file.hasSuffix(".spot") && FileManager.default.fileExists(atPath: file, isDirectory: &isFolder) && isFolder.boolValue else {
                    throw SpotError.failed(1, "`\(file)` is not a spot folder or a link to one spot. Give the path of a folder whose name ends in .spot, or an https link to one spot.")
                }
                guard await app.openStore(source: file) else { throw SpotError.failed(1, "Openspot did not open the Store.") }
                return ""
            }
            if let id {
                let config = places.config.read()
                let sources = places.foundStores(in: config)
                let known = Self.catalog(in: places).item(id) != nil || sources.contains { $0.fetch(id) != nil }
                guard known else { throw SpotError.failed(1, "`\(id)` is not a spot of the Store. Run `openspot store list` to see each one.") }
            }
            guard await app.openStore(id, search: search) else { throw SpotError.failed(1, "Openspot did not open the Store.") }
            return ""
        }
    }


}
