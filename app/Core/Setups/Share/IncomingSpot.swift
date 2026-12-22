import Foundation

struct IncomingSpot: Sendable {
    enum Source: Equatable, Sendable {
        case store, file
    }

    struct New: Sendable {
        let author: String
        let source: Source
        let isClash: Bool
        let scripts: [Spot]
        let review: ReviewSpot
        let contents: Data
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

    init(_ part: SetupFile.Part, me: String?, stores: [StoreSource], places: AppPlaces) {
        do {
            let package = try part.package.get()
            let proof = try package.checkedProof(by: places.knownChains)
            let review = try ReviewSpot(spot: package, folder: nil, core: places.spots.core, chains: places.knownChains)
            let scripts = try ReviewSpot.scan(of: package).files.flatMap(\.spots)
            guard !places.spots.ships(id: part.id) else {
                self.init(refusing: part.id, "Openspot comes with a spot of the same name.")
                return
            }
            let mine = places.spots.url.appendingPathComponent(part.root, isDirectory: true)
            let isThere = FileManager.default.fileExists(atPath: mine.path)
            let source: Source = Self.offer(part.id, by: proof, in: stores) == nil ? .file : .store
            let new = New(author: proof.signer.name, source: source, isClash: isThere, scripts: scripts, review: review, contents: part.contents)
            let isMine = isThere && Self.isSame(mine, as: package, by: proof, me: me)
            self.init(id: part.id, name: review.name, symbol: review.symbol, standing: isMine ? .yours : .new(new))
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
        case .new(let new): "\(new.source == .store ? "From the Store." : "From this file, with no updates.") Signed by \(new.author)"
        case .refused(let reason): "Can't be added. \(reason)"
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

    func install(_ clash: SpotClash?, in places: AppPlaces) async throws -> [(old: String, new: String)]? {
        guard let new else { return nil }
        let found = try await fetch(new, in: places)
        let catalog = SpotCatalog(places: places, config: places.config.read(), stores: [])
        guard let install = try catalog.install(id, in: places, from: found, command: "openspot spot add") else { return [] }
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

    private func fetch(_ new: New, in places: AppPlaces) async throws -> StoreSource {
        if new.source == .store {
            let proof = try new.review.shared.checkedProof()
            let stores = places.foundStores(in: places.config.read())
            if let store = Self.offer(id, by: proof, in: stores), let relay = store.relay, (try? await places.getStoreSpot(id, in: relay)) != nil { return store }
        }
        let hash = FileHash.hex(of: new.contents).prefix(16)
        let kept = places.config.keptStores.deletingLastPathComponent().appendingPathComponent("\(StoreSource.fetchedName)/\(hash)", isDirectory: true)
        try FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)
        let url = kept.appendingPathComponent(id).appendingPathExtension(SpotPackage.fileExtension)
        try new.contents.write(to: url, options: .atomic)
        return try StoreSource(file: url)
    }
}
