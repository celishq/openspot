import Foundation

extension StoreCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app) = (context.places, context.app)
        return switch self {
        case .list(let form):
            CommandAnswer.work {
                _ = try places.lock.entries()
                await places.refreshStores(now: RunClock().now())
                if await InstalledSpots(places: places).takeEachWithNoNewPower() { await app?.spotsChanged() }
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
                let unchecked = await places.refreshStores(now: RunClock().now(), within: 0)?.errorDescription
                let said: String
                do {
                    said = try await InstalledSpots(places: places).update(id, isConfirmed: isConfirmed)
                } catch let fault as ServerFault {
                    await app?.spotsChanged()
                    throw ServerFault.other([fault.errorDescription, unchecked].compactMap { $0 }.joined(separator: "\n"))
                }
                await app?.spotsChanged()
                if let unchecked { throw ServerFault.other(said + unchecked) }
                return said
            }
        case .revert(let id, let isConfirmed):
            CommandAnswer.work {
                let said = try await InstalledSpots(places: places).revert(id, isConfirmed: isConfirmed)
                await app?.spotsChanged()
                return said
            }
        case .add(let path):
            CommandAnswer.work { throw StoreSource.refuse(path) }
        case .open(let id, let search, let file):
            open(id, search: search, file: file, in: context)
        case .proposed(let form):
            moderate(in: context, as: "store proposed") { try await $0.proposed(form) }
        case .releases(let form):
            moderate(in: context, as: "store releases") { try await OwnReleases(store: $0.store, network: $0.network, account: $0.account).text(form) }
        case .approve(let event):
            moderate(in: context, as: "store approve \(event)") { try await $0.judge(event, .approved) }
        case .reject(let event, let reason):
            moderate(in: context, as: "store reject \(event)") { try await $0.judge(event, .rejected, reason: reason) }
        case .remove(let spot, let reason):
            moderate(in: context, as: "store remove \(spot)") { try await $0.remove(spot, reason: reason) }
        }
    }

    private func moderate(in context: CallContext, as call: String, _ act: @escaping @Sendable (StoreModeration) async throws -> String) -> CommandAPI.Work {
        guard let account = context.account else { return CommandAnswer.notRunning(call) }
        return CommandAnswer.work { [places = context.places] in
            guard let network = places.network else { throw ServerFault.noNetwork }
            return try await act(StoreModeration(store: places.defaultStore(in: places.config.read()), network: network, account: account, known: places.knownReleases))
        }
    }

    private static func catalog(in places: AppPlaces) -> SpotCatalog {
        let config = places.config.read()
        return SpotCatalog(places: places, config: config, stores: places.foundStores(in: config))
    }

    private func open(_ id: String?, search: String?, file: String?, in context: CallContext) -> CommandAPI.Work {
        guard let app = context.app else { return CommandAnswer.notRunning(["store open", id].compactMap { $0 }.joined(separator: " ")) }
        if let id, StoreProposal.isEvent(id), let account = context.account {
            return CommandAnswer.work { [places = context.places] in
                guard let network = places.network else { throw ServerFault.noNetwork }
                let moderation = StoreModeration(store: places.defaultStore(in: places.config.read()), network: network, account: account, known: places.knownReleases)
                let title = places.knownReleases[id].map { "\($0.title) Version \($0.last.version)" }
                let isOpen = try await app.openStore(proposal: id, title: title) { try await moderation.fetch(id, into: places.proposals) }
                guard isOpen else { throw SpotError.failed(1, "Openspot did not open the Store.") }
                return try StoreSource(file: StoreModeration.file(of: id, in: places.proposals)).folder.path + "\n"
            }
        }
        return CommandAnswer.work { [places = context.places] in
            if let file {
                var isFolder: ObjCBool = false
                let isLink = StoreSource.namesImport(file)
                guard isLink || FileManager.default.fileExists(atPath: file, isDirectory: &isFolder) && isFolder.boolValue else {
                    throw SpotError.failed(1, "`\(file)` is not a folder or a link. Give the path of a folder of spots or of one spot folder, an https link to one spot, or a GitHub link.")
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
