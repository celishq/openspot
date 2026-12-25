import Foundation

public struct SpotCatalog: Sendable {
    public struct Item: Sendable {
        public let id: String
        public let spot: Spot
        public let size: SpotSize
        public let hasSample: Bool
        public let store: StoreSource?
        public let revision: SpotRevision?
        public let copy: SpotCopy

        public var isAdded: Bool {
            copy != .missing
        }

        var isCore: Bool {
            copy == .core
        }

        public var origin: SpotOrigin {
            store != nil ? .store : isCore ? .core : .mine
        }

        public var step: String {
            guard isAdded else { return "get" }
            return "added"
        }

        public var package: URL? {
            store == nil ? nil : spot.url.deletingLastPathComponent()
        }
    }

    let folder: SpotsFolder
    let arrangement: SpotChoices
    let stores: [StoreSource]
    let lock: SpotLock?

    public init(folder: SpotsFolder, arrangement: SpotChoices, stores: [StoreSource], lock: SpotLock? = nil) {
        self.folder = folder
        self.arrangement = arrangement
        self.stores = stores
        self.lock = lock
    }

    public init(places: AppPlaces, config: Config, stores: [StoreSource]) {
        self.init(folder: places.spots, arrangement: config.arrangement, stores: stores, lock: places.lock)
    }

    public func read(only id: String? = nil) -> [Item] {
        let own = (try? folder.scanOwn()) ?? ScanResult(files: [], refused: [])
        let ownIDs = Set(own.files.map(\.id))
        let entries = (try? lock?.entries()) ?? []
        let wanted = { (other: String) in id == nil || id == other }
        let core = folder.coreChoices().filter { !ownIDs.contains(SpotsFolder.coreID(of: $0)) && wanted(SpotsFolder.coreID(of: $0)) }.map { spot in
            item(spot, id: SpotsFolder.coreID(of: spot), copy: .core)
        }
        let mine = own.files.filter { wanted($0.id) }.compactMap { file in
            file.spots.first.map { spot in
                let copy = lock.flatMap { lock in entries.first { $0.holds(file.id) }.flatMap { InstalledSpots.state(of: $0, in: folder.url, lock: lock) } }
                return item(spot, id: file.id, copy: copy?.state ?? .same, revision: copy?.revision)
            }
        }
        let stored = stores.flatMap { store in
            store.spots().filter { !ownIDs.contains($0.id) && wanted($0.id) }.compactMap { file in
                file.spots.first.map { spot in
                    item(spot, id: file.id, copy: .missing, store: store, revision: lock == nil ? nil : try? SpotRevisions.kept.revision(of: spot.url.deletingLastPathComponent()))
                }
            }
        }
        var seen = Set<String>()
        return (core + mine + stored).filter { seen.insert($0.id).inserted }.sorted { $0.spot.comesBefore($1.spot) }
    }

    public func readItem(_ id: String) -> Item? {
        read(only: id).first
    }

    private func item(
        _ spot: Spot, id: String, copy: SpotCopy, store: StoreSource? = nil, revision: SpotRevision? = nil
    ) -> Item {
        Item(
            id: id, spot: spot, size: arrangement.size(of: id) ?? spot.size,
            hasSample: SpotSample.exists(in: spot.folder), store: store, revision: revision, copy: copy
        )
    }

    private static func readOffer(of id: String, in stores: [StoreSource]) -> (name: String, folder: URL, source: StoreSource)? {
        for source in stores {
            if let spot = source.spots().first(where: { $0.id == id })?.spots.first, let folder = source.find(id) { return (spot.name, folder, source) }
        }
        return nil
    }

    func install(_ id: String, in places: AppPlaces, from source: StoreSource? = nil, command: String? = nil, reviewed: ReviewedFiles? = nil) throws -> SpotInstall? {
        if readItem(id)?.isCore == true { return nil }
        guard let found = Self.readOffer(of: id, in: source.map { [$0] } ?? stores) else {
            guard readItem(id) != nil else {
                throw SpotError.failed(1, "`\(id)` is not a spot of the store. Run `openspot store list` to see each one.")
            }
            return nil
        }
        return SpotInstall(
            id: id, name: found.name, source: found.folder, origin: try found.source.origin(of: found.folder, named: found.name),
            reviewed: try reviewed ?? found.source.readPackage().map(ReviewedFiles.package) ?? .hash(SpotRevision.hash(of: found.folder)), spots: folder.url, core: folder.core, lock: places.lock, config: places.config,
            command: command ?? "openspot store get \(id)", trash: places.trash
        )
    }

    func text(_ form: PrintForm, now: Date = RunClock().now()) throws -> String {
        try form.text(of: read().map { Printed($0, now: now) })
    }

    private struct Printed: PrintedRecord {
        let id, name, icon, size, origin, step: String
        let detail, path, store, updated, copy: String?
        let readme: [String]
        let added, sample: Bool

        var blocks: [[(String, String?)]] {
            [[
                ("item", id), ("title", name), ("icon", icon), ("detail", detail), ("size", size), ("origin", origin), ("added", String(added)), ("step", step),
                ("path", path), ("store", store), ("sample", sample ? "true" : nil), ("updated", updated), ("copy", copy)
            ] + readme.map { ("readme", $0) }]
        }

        init(_ item: Item, now: Date) {
            id = item.id
            name = item.spot.name
            icon = item.spot.picture
            detail = item.spot.subtitle
            size = item.size.name
            origin = item.origin.rawValue
            added = item.isAdded
            step = item.step
            sample = item.hasSample
            path = item.package?.path
            store = item.store?.url.path
            readme = Readme(Readme.read(at: Readme.url(beside: item.spot.url)), in: item.spot.url.deletingLastPathComponent()).lines
            updated = item.revision?.day(now: now)
            copy = [.edited, .update].contains(item.copy) ? item.copy.rawValue : nil
        }
    }
}
