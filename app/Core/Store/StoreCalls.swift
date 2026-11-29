import Foundation

struct StoreCalls {
    let places: AppPlaces
    let app: (any RunningApp)?

    private static func catalog(in places: AppPlaces) -> SpotCatalog {
        let config = places.config.read()
        return SpotCatalog(places: places, config: config, stores: places.foundStores(in: config))
    }

    static func refresh(_ places: AppPlaces) async {
        _ = await StoreSource.refresh(places.foundStores(in: places.config.read()), fetch: places.fetch, now: RunClock().now())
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
            let expanded = (path as NSString).expandingTildeInPath
            let said = expanded.hasPrefix("/")
                ? try StoreSource.add(URL(fileURLWithPath: expanded), to: places.config)
                : try await StoreSource.add(link: path, to: places.config, fetch: places.fetch, now: RunClock().now())
            await app?.spotsChanged()
            return said
        }
    }

    func remove(_ path: String) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            let expanded = (path as NSString).expandingTildeInPath
            let said = expanded.hasPrefix("/")
                ? try StoreSource.remove(URL(fileURLWithPath: expanded), from: places.config)
                : try StoreSource.remove(link: path, from: places.config)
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
            await Self.refresh(places)
            if await SpotUpdate(places: places).takeEachWithNoNewPower() { await app?.spotsChanged() }
            return try Self.catalog(in: places).text(form)
        }
    }

    func update(_ id: String?, isConfirmed: Bool) -> CommandAPI.Work {
        CommandAnswer.work { [places, app] in
            await Self.refresh(places)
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

    func open(_ id: String?, search: String?) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning(["store open", id].compactMap { $0 }.joined(separator: " ")) }
        return CommandAnswer.work { [places] in
            if let id {
                let config = places.config.read()
                let sources = StoreSource.all(builtIn: places.builtInStore, config: config)
                let known = Self.catalog(in: places).item(id) != nil || sources.contains { $0.fetch(id) != nil }
                guard known else { throw SpotError.failed(1, "`\(id)` is not a spot of the Store. Run `openspot store list` to see each one.") }
            }
            guard await app.openStore(id, search: search) else { throw SpotError.failed(1, "Openspot did not open the Store.") }
            return ""
        }
    }


}
