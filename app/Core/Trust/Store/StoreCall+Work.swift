import Foundation

extension StoreCall {
    private struct PrintedFolder: PrintedRecord {
        let store, name: String
        let found, builtin: Bool

        var blocks: [[(String, String?)]] {
            [[("item", store), ("title", name), ("found", String(found)), ("builtin", builtin ? "true" : nil)]]
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app) = (context.places, context.app)
        return switch self {
        case .list(let form):
            CommandAnswer.work {
                _ = try places.lock.entries()
                await places.refreshStores(now: RunClock().now())
                if await SpotUpdate(places: places).takeEachWithNoNewPower() { await app?.spotsChanged() }
                return try Self.catalog(in: places).text(form)
            }
        case .get(let id, let isConfirmed, let clash):
            CommandAnswer.work {
                await places.refreshStores(now: RunClock().now())
                try await places.getStoreSpot(id)
                let catalog = Self.catalog(in: places)
                guard let install = try catalog.install(id, in: places) else {
                    return "\(catalog.readItem(id)?.spot.name ?? id) is one of your spots already.\n"
                }
                let said = try await install.run(clash, isConfirmed: isConfirmed)
                await app?.spotsChanged()
                return said
            }
        case .update(let id, let isConfirmed):
            CommandAnswer.work {
                let unchecked = await places.refreshStores(now: RunClock().now(), force: true).failure?.errorDescription
                let said: String
                do {
                    said = try await SpotUpdate(places: places).run(id, isConfirmed: isConfirmed)
                } catch let fault as StoreFault {
                    await app?.spotsChanged()
                    throw StoreFault.other([fault.errorDescription, unchecked].compactMap { $0 }.joined(separator: "\n"))
                }
                await app?.spotsChanged()
                if let unchecked { throw StoreFault.other(said + unchecked) }
                return said
            }
        case .revert(let id, let isConfirmed):
            CommandAnswer.work {
                let said = try await SpotUpdate(places: places).revert(id, isConfirmed: isConfirmed)
                await app?.spotsChanged()
                return said
            }
        case .add(let path):
            CommandAnswer.work {
                let said = try StoreSource.read(path).add(to: places.config)
                await app?.spotsChanged()
                return said
            }
        case .remove(let path):
            CommandAnswer.work {
                let said = try StoreSource.remove(path, from: places.config)
                await app?.spotsChanged()
                return said
            }
        case .folders(let form):
            CommandAnswer.work {
                let stores = places.foundStores(in: places.config.read())
                return try form.text(of: stores.map { PrintedFolder(store: $0.address, name: $0.name, found: $0.exists(), builtin: $0.isBuiltIn) })
            }
        case .open(let id, let search, let file):
            open(id, search: search, file: file, in: context)
        case .proposed:
            moderate(in: context, as: "store proposed") { try await $0.proposed() }
        case .approve(let event):
            moderate(in: context, as: "store approve \(event)") { try await $0.approve(event) }
        }
    }

    private func moderate(in context: CallContext, as call: String, _ act: @escaping @Sendable (StoreModeration) async throws -> String) -> CommandAPI.Work {
        guard let account = context.account else { return CommandAnswer.notRunning(call) }
        return CommandAnswer.work { [places = context.places] in
            guard let network = places.network else { throw StoreFault.noNetwork }
            return try await act(StoreModeration(store: places.relayStore(in: places.config.read()), network: network, account: account))
        }
    }

    private static func catalog(in places: AppPlaces) -> SpotCatalog {
        let config = places.config.read()
        return SpotCatalog(places: places, config: config, stores: places.foundStores(in: config))
    }

    private func open(_ id: String?, search: String?, file: String?, in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning(["store open", id].compactMap { $0 }.joined(separator: " ")) }
        return CommandAnswer.work { [places = context.places] in
            if let file {
                var isFolder: ObjCBool = false
                let isLink = StoreSource.namesImport(file)
                guard isLink || file.hasSuffix(".spot") && FileManager.default.fileExists(atPath: file, isDirectory: &isFolder) && isFolder.boolValue else {
                    throw SpotError.failed(1, "`\(file)` is not a spot folder or a link. Give the path of a folder whose name ends in .spot, an https link to one spot, or a GitHub link.")
                }
                guard await app.openStore(source: file) else { throw SpotError.failed(1, "Openspot did not open the Store.") }
                return ""
            }
            if let id {
                let config = places.config.read()
                let sources = places.foundStores(in: config)
                let known = Self.catalog(in: places).readItem(id) != nil || sources.contains { $0.find(id) != nil }
                guard known else { throw SpotError.failed(1, "`\(id)` is not a spot of the Store. Run `openspot store list` to see each one.") }
            }
            guard await app.openStore(id, search: search) else { throw SpotError.failed(1, "Openspot did not open the Store.") }
            return ""
        }
    }
}
