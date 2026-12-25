import Foundation

struct IncomingSpot: Sendable {
    enum Source: Equatable, Sendable {
        case store(StoreSource)
        case file(Data)
    }

    struct New: Sendable {
        let author: String
        let source: Source
        let isClash: Bool
        let scripts: [Spot]
        let review: ReviewSpot

        var isFromStore: Bool {
            if case .store = source { true } else { false }
        }
    }

    enum Standing: Sendable {
        case yours
        case new(New)
        case refused(String)
    }

    let id: String
    let name: String
    let symbol: String
    let standing: Standing

    private init(id: String, name: String, symbol: String, standing: Standing) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.standing = standing
    }

    private init(refusing id: String, _ reason: String) {
        self.init(id: id, name: id, symbol: "exclamationmark.triangle", standing: .refused(reason))
    }

    private init(_ part: SetupFile.Part, me: String?, store: StoreSource?, places: AppPlaces) {
        do {
            let sent = try part.package.get()
            let offered = try store.flatMap { $0.find(part.id) }.map(SpotPackage.init(contentsOf:))
            let package = offered ?? sent
            let proof = try package.checkedProof(by: places.knownChains)
            let review = try ReviewSpot(spot: package, folder: nil, core: places.spots.core, chains: places.knownChains)
            let scripts = try ReviewSpot.scan(of: package).files.flatMap(\.spots)
            guard !places.spots.ships(id: part.id) else {
                self.init(refusing: part.id, "Openspot comes with a spot of the same name.")
                return
            }
            let isThere = FileManager.default.fileExists(atPath: places.spots.url.appendingPathComponent(part.root).path)
            let source = offered == nil ? nil : store.map(Source.store)
            let new = New(author: proof.signer.name, source: source ?? .file(part.contents), isClash: isThere, scripts: scripts, review: review)
            self.init(id: part.id, name: review.name, symbol: review.symbol, standing: Self.isYours(part, me: me, in: places) ? .yours : .new(new))
        } catch {
            self.init(refusing: part.id, (error as? SpotError)?.reason ?? error.localizedDescription)
        }
    }

    var new: New? {
        if case .new(let new) = standing { new } else { nil }
    }

    var words: String {
        switch standing {
        case .yours: "You have it"
        case .new(let new): "\(new.isFromStore ? "From the Store." : "From this file, with no updates.") Signed by \(new.author)"
        case .refused(let reason): "Can't be added. \(reason)"
        }
    }

    private static func isYours(_ part: SetupFile.Part, me: String?, in places: AppPlaces) -> Bool {
        let mine = places.spots.url.appendingPathComponent(part.root, isDirectory: true)
        guard FileManager.default.fileExists(atPath: mine.path), let sent = try? part.package.get(), let proof = sent.proof else { return false }
        if let installed = SpotProof(installedIn: mine) { return installed.owner.id == proof.owner.id && installed.last.spot == proof.last.spot }
        if proof.owner.id == me { return true }
        return (try? SpotPackage(contentsOf: mine)).map { SpotDigest($0.releaseFiles).written == SpotDigest(sent.releaseFiles).written } ?? false
    }

    static func readAll(of file: SetupFile, in places: AppPlaces) async -> [IncomingSpot] {
        let stores = places.foundStores(in: places.config.read())
        let me = try? places.account.record()?.account
        var spots: [IncomingSpot] = []
        for part in file.parts {
            spots.append(IncomingSpot(part, me: me, store: await fetchOffer(of: part, me: me, in: stores, places: places), places: places))
        }
        return spots
    }

    private static func fetchOffer(of part: SetupFile.Part, me: String?, in stores: [StoreSource], places: AppPlaces) async -> StoreSource? {
        guard let proof = (try? part.package.get())?.proof, !isYours(part, me: me, in: places), let store = stores.first(where: { store in
            store.find(part.id).flatMap(SpotProof.init(installedIn:)).map { $0.owner.id == proof.owner.id && $0.last.spot == proof.last.spot && $0.version >= proof.version } ?? false
        }), let relay = store.relay, (try? await places.getStoreSpot(part.id, in: relay)) != nil else { return nil }
        return store
    }

    func install(_ clash: SpotClash?, in places: AppPlaces) async throws -> [(old: String, new: String)]? {
        guard let new else { return nil }
        let catalog = SpotCatalog(places: places, config: places.config.read(), stores: [])
        guard let install = try catalog.install(id, in: places, from: place(new.source, in: places), command: "openspot spot add", reviewed: ReviewedFiles(new.review.shared)) else { return [] }
        let landed = install.landing(clash)
        let isReplaced = install.clashes() && clash == .replace
        let ids = new.scripts.map { (old: $0.id, new: landed + $0.id.dropFirst(id.count)) }
        let before = places.config.read()
        if !isReplaced {
            try places.config.change { config in ids.forEach { config.set(setting: ReservedSetting.enabled, of: $0.new, to: "false") } }
        }
        do {
            _ = try await install.run(clash, isConfirmed: true)
        } catch {
            try places.config.change { config in ids.forEach { config.set(setting: ReservedSetting.enabled, of: $0.new, to: before.setting(ReservedSetting.enabled, of: $0.new)) } }
            throw error
        }
        return ids
    }

    private func place(_ source: Source, in places: AppPlaces) throws -> StoreSource {
        switch source {
        case .store(let store): return store
        case .file(let contents):
            let hash = FileHash.hex(of: contents).prefix(16)
            let kept = places.config.keptStores.deletingLastPathComponent().appendingPathComponent("\(StoreSource.fetchedName)/\(hash)", isDirectory: true)
            try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
            let url = kept.appendingPathComponent(id).appendingPathExtension(SpotPackage.fileExtension)
            try contents.write(to: url, options: .atomic)
            return try StoreSource(file: url)
        }
    }
}
