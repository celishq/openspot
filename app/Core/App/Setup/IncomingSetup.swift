import Foundation

public struct IncomingSetup: Sendable {
    enum Origin: Equatable, Sendable {
        case yours, store, file, refused(String)
    }

    struct Item: Sendable {
        let id: String
        let name: String
        let symbol: String
        let author: String?
        let origin: Origin
        let isClash: Bool
        let spots: [Spot]
        let review: ReviewSpot?
        let contents: Data

        var isNew: Bool {
            origin == .store || origin == .file
        }
    }

    let file: SetupFile
    let items: [Item]
    let mine: [String: Spot]
    let defaults: SpotChoices
    let places: AppPlaces
    let themes: ThemeFolder

    @concurrent
    static func read(_ url: URL, in places: AppPlaces, themes: ThemeFolder) async throws -> IncomingSetup {
        let file = try SetupFile(contentsOf: url)
        if !file.parts.isEmpty { await places.refreshStores(now: RunClock().now()) }
        return IncomingSetup(file: file, places: places, themes: themes)
    }

    init(file: SetupFile, places: AppPlaces, themes: ThemeFolder) {
        self.file = file
        self.places = places
        self.themes = themes
        let stores = places.foundStores(in: places.config.read())
        let me = try? places.account.record()?.account
        mine = Dictionary(((try? places.spots.scan())?.spots ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        defaults = places.readDefaultConfig().arrangement
        items = file.parts.map { Self.item($0, me: me, stores: stores, places: places) }
    }

    private static func item(_ part: SetupFile.Part, me: String?, stores: [StoreSource], places: AppPlaces) -> Item {
        func refused(_ reason: String) -> Item {
            Item(id: part.id, name: part.id, symbol: "exclamationmark.triangle", author: nil, origin: .refused(reason), isClash: false, spots: [], review: nil, contents: part.contents)
        }
        do {
            let package = try part.package.get()
            let proof = try package.checkedProof(by: places.knownChains)
            let review = try ReviewSpot(spot: package, folder: nil, core: places.spots.core, chains: places.knownChains)
            let spots = try ReviewSpot.scan(of: package).files.flatMap(\.spots)
            if places.spots.ships(id: part.id) { return refused("Openspot comes with a spot of the same name.") }
            let mine = places.spots.url.appendingPathComponent(part.root, isDirectory: true)
            let isThere = FileManager.default.fileExists(atPath: mine.path)
            let isSame = isThere && isSame(mine, as: package, by: proof, me: me)
            let origin: Origin = isSame ? .yours : offer(part.id, by: proof, in: stores) == nil ? .file : .store
            return Item(id: part.id, name: review.name, symbol: review.symbol, author: proof.author.name, origin: origin, isClash: isThere && !isSame, spots: spots, review: review, contents: part.contents)
        } catch {
            return refused((error as? SpotError)?.reason ?? error.localizedDescription)
        }
    }

    private static func isSame(_ mine: URL, as package: SpotPackage, by proof: SpotProof, me: String?) -> Bool {
        if let installed = SpotProof(installedIn: mine) { return installed.owner.id == proof.owner.id && installed.last.spot == proof.last.spot }
        if proof.owner.id == me { return true }
        return (try? SpotPackage(contentsOf: mine)).map { SpotDigest($0.releaseFiles).written == SpotDigest(package.releaseFiles).written } ?? false
    }

    private static func offer(_ id: String, by proof: SpotProof, in stores: [StoreSource]) -> StoreSource? {
        stores.first { store in
            store.find(id).flatMap(SpotProof.init(installedIn:)).map { $0.owner.id == proof.owner.id && $0.last.spot == proof.last.spot && $0.version >= proof.version } ?? false
        }
    }

    var clashes: [Item] {
        items.filter(\.isClash)
    }

    var refused: [Item] {
        items.filter { if case .refused = $0.origin { true } else { false } }
    }

    func summary(asking command: String) -> String {
        let new = items.filter(\.isNew).compactMap { item in item.review.map { "\($0.summary)\(Self.words(of: item))\n" } }
        let cannot = refused.map { "\($0.name)\n\(Self.words(of: $0))\n" }
        return (["The setup \(file.name)\n"] + new + cannot + ["Openspot added nothing. Run `\(command) --yes` to add it."]).joined(separator: "\n")
    }

    static func words(of item: Item) -> String {
        let author = item.author.map { "Signed by \($0)" } ?? ""
        return switch item.origin {
        case .yours: "You have it"
        case .store: "From the Store. \(author)"
        case .file: "From this file, with no updates. \(author)"
        case .refused(let reason): "Can't be added. \(reason)"
        }
    }

    @concurrent
    func add(_ clash: SpotClash?) async throws -> String {
        guard clash != nil || clashes.isEmpty else {
            throw SpotError.failed(1, "You have another spot named \(ListFormatter.localizedString(byJoining: clashes.map(\.name))). Add `--replace` to move yours to the Trash, or `--keep-both` to keep each.")
        }
        var config = file.config
        var added: [String] = []
        var faults = refused.map { "\($0.name): \(Self.words(of: $0))" }
        for item in items where item.isNew {
            do {
                let landed = try await install(item, clash)
                if landed != item.id {
                    for spot in item.spots { config.rename(spot: spot.id, to: landed + spot.id.dropFirst(item.id.count)) }
                }
                added.append(item.name)
            } catch {
                faults.append("\(item.name): \((error as? SpotError)?.reason ?? error.localizedDescription)")
            }
        }
        if let theme = file.theme, let name = config.theme { config.set(theme: try themes.add(theme, as: name)) }
        let name = try SetupFolder(places: places).add(file.name, config)
        let spots = added.isEmpty ? "" : ", with \(ListFormatter.localizedString(byJoining: added))"
        return "Added the setup \(name)\(spots). To switch to it, run `openspot setup use '\(name)'`.\n" + faults.map { "Left out \($0)\n" }.joined()
    }

    private func install(_ item: Item, _ clash: SpotClash?) async throws -> String {
        let found = try await source(of: item)
        let catalog = SpotCatalog(places: places, config: places.config.read(), stores: [])
        guard let install = try catalog.install(item.id, in: places, from: found, command: "openspot spot add") else { return item.id }
        let landed = install.landing(clash)
        let isReplaced = install.clashes() && clash == .replace
        let ids = item.spots.map { landed + $0.id.dropFirst(item.id.count) }
        let before = places.config.read()
        if !isReplaced {
            try places.config.change { config in ids.forEach { config.set(setting: ReservedSetting.enabled, of: $0, to: "false") } }
        }
        do {
            _ = try await install.run(clash, isConfirmed: true)
        } catch {
            try places.config.change { config in ids.forEach { config.set(setting: ReservedSetting.enabled, of: $0, to: before.setting(ReservedSetting.enabled, of: $0)) } }
            throw error
        }
        return landed
    }

    private func source(of item: Item) async throws -> StoreSource {
        if item.origin == .store, let proof = try item.review?.shared.checkedProof() {
            let stores = places.foundStores(in: places.config.read())
            if let store = Self.offer(item.id, by: proof, in: stores), let relay = store.relay, (try? await places.getStoreSpot(item.id, in: relay)) != nil { return store }
        }
        let hash = FileHash.hex(of: item.contents).prefix(16)
        let kept = places.config.keptStores.deletingLastPathComponent().appendingPathComponent("\(StoreSource.fetchedName)/\(hash)", isDirectory: true)
        try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
        let url = kept.appendingPathComponent(item.id).appendingPathExtension(SpotPackage.fileExtension)
        try item.contents.write(to: url, options: .atomic)
        return try StoreSource(file: url)
    }
}
