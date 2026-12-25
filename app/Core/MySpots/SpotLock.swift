import Foundation

public struct SpotLock: Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public let source: String
        public let commit: String?
        public let paths: [String]
        public let hash: String?
        public let uses: [SpotUse]
        public var canDo: [String]
        public var spot: String?
        public var account: String?
        public var release: String?
        public var revision: String?

        public var name: String {
            SpotID(path: paths.first ?? source).name
        }

        var folders: Set<String> {
            Set(paths.compactMap { $0.split(separator: "/").first.map(String.init) })
        }

        func holds(_ id: String) -> Bool {
            paths.contains { path in
                SpotID(id).isSameFolder(as: SpotID(path: path))
            }
        }

        public init(source: String, commit: String?, paths: [String], hash: String?, uses: [SpotUse], canDo: [String] = [], spot: String? = nil, account: String? = nil, release: String? = nil, revision: String? = nil) {
            self.source = source
            self.commit = commit
            self.paths = paths
            self.hash = hash
            self.uses = uses
            self.canDo = canDo
            self.spot = spot
            self.account = account
            self.release = release
            self.revision = revision
        }

        private enum CodingKeys: String, CodingKey {
            case source, commit, paths, hash, uses, canDo, spot, account, release, revision, version
        }

        public init(from decoder: Decoder) throws {
            let values = try decoder.container(keyedBy: CodingKeys.self)
            try self.init(
                source: values.decode(String.self, forKey: .source), commit: values.decodeIfPresent(String.self, forKey: .commit),
                paths: values.decode([String].self, forKey: .paths), hash: values.decodeIfPresent(String.self, forKey: .hash),
                uses: values.decode([SpotUse].self, forKey: .uses), canDo: values.decodeIfPresent([String].self, forKey: .canDo) ?? [],
                spot: values.decodeIfPresent(String.self, forKey: .spot), account: values.decodeIfPresent(String.self, forKey: .account),
                release: values.decodeIfPresent(String.self, forKey: .release),
                revision: values.decodeIfPresent(String.self, forKey: .revision) ?? values.decodeIfPresent(String.self, forKey: .version)
            )
        }

        public func encode(to encoder: Encoder) throws {
            var values = encoder.container(keyedBy: CodingKeys.self)
            try values.encode(source, forKey: .source)
            try values.encodeIfPresent(commit, forKey: .commit)
            try values.encode(paths, forKey: .paths)
            try values.encodeIfPresent(hash, forKey: .hash)
            try values.encode(uses, forKey: .uses)
            try values.encode(canDo, forKey: .canDo)
            try values.encodeIfPresent(spot, forKey: .spot)
            try values.encodeIfPresent(account, forKey: .account)
            try values.encodeIfPresent(release, forKey: .release)
            try values.encodeIfPresent(revision, forKey: .revision)
        }

        var addedLine: String {
            commit.map { "Added \(name) at \($0.prefix(7)).\n" } ?? "Added \(name).\n"
        }

        var updatedLine: String {
            commit.map { "Updated \(name) to \($0.prefix(7)).\n" } ?? "Updated \(name).\n"
        }
    }

    private struct Facts {
        let hash: String
        let uses: [SpotUse]
        let review: Result<SpotCanDo, SpotError>
        let proof: SpotProof?
        let blobs: [String: Data]

        var canDo: [String] {
            switch review {
            case .success(let canDo): canDo.keys
            case .failure(let fault): [fault.reason]
            }
        }

        func added(over kept: [String]) -> [String] {
            switch review {
            case .success(let canDo): canDo.added(over: kept)
            case .failure(let fault): kept.contains(fault.reason) ? [] : [fault.reason]
            }
        }
    }

    private static let name = "spots.lock"
    private static let changed = SpotError.fault("The file changed after you looked at it, so Openspot added nothing. Open it again to see it.")

    static let formerStore = "openspot:"

    public let url: URL
    public let environment: [String: String]
    let network: StoreNetwork?
    let fetch: Fetch
    let account: AccountStore?
    let config: ConfigFile?
    let servers: OpenspotServers

    public init(url: URL, environment: [String: String] = ProcessInfo.processInfo.environment, network: StoreNetwork? = nil, fetch: Fetch = Fetch(), account: AccountStore? = nil, config: ConfigFile? = nil, servers: OpenspotServers = .of()) {
        self.url = url
        self.environment = environment
        self.network = network
        self.fetch = fetch
        self.account = account
        self.config = config
        self.servers = servers
    }

    public static func == (one: SpotLock, other: SpotLock) -> Bool {
        one.url == other.url && one.environment == other.environment && one.config == other.config
    }

    public static func standard(environment: [String: String], home: URL = FileManager.default.homeDirectoryForCurrentUser, network: StoreNetwork? = nil, fetch: Fetch = Fetch(), account: AccountStore? = nil, config: ConfigFile? = nil, servers: OpenspotServers = .of()) -> SpotLock {
        SpotLock(url: SpotsFolder.config(environment: environment, home: home).appendingPathComponent(name), environment: environment, network: network, fetch: fetch, account: account, config: config, servers: servers)
    }

    public func entries() throws -> [Entry] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        guard let entries = try? JSONDecoder().decode([Entry].self, from: data) else {
            throw SpotError.fault("Openspot cannot read \(url.path). Fix it or delete it, then try again.")
        }
        return entries
    }

    func add(
        _ source: SpotSource,
        to folder: URL,
        isConfirmed: Bool = false,
        landing: SpotLanding = .add(nil),
        reviewed: ReviewedFiles? = nil,
        asking: String? = nil,
        authorize: Authorization? = nil,
        discard: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    ) async throws -> String {
        try await FileLock(beside: url).hold {
            let old = try entries().first { entry in (landing.predecessor.map { entry.source == $0 } ?? source.isRecorded(as: entry.source)) && (landing.folder == nil || entry.folders == [landing.folder]) }
            var facts: Facts?
            let command = landing.command ?? "openspot spot add \(source.argument) --yes"
            let (commit, paths) = try await source.add(to: folder, at: nil, base: environment, relay: relayStore(for: source), network: network, fetch: fetch, account: account, authorize: authorize, landing: landing, replacing: old?.paths ?? [], discard: discard) { work, paths in
                if let reviewed, try !reviewed.areSame(as: paths, in: work) { throw Self.changed }
                let new = try Self.facts(of: paths, in: work, chains: chains(beside: folder))
                if old == nil, !isConfirmed {
                    let confirm = asking ?? "Openspot added nothing. Run `openspot spot add \(source.argument) --yes` to add it."
                    let review: ReviewSpot
                    do {
                        review = try ReviewSpot(spot: SpotPackage(paths: paths, in: work), folder: folder, core: SpotsFolder.core(environment: environment), chains: chains(beside: folder))
                    } catch {
                        throw SpotError.fault("Openspot cannot review it: \((error as? SpotError)?.reason ?? error.localizedDescription)\n\(confirm)")
                    }
                    if !review.trust.isEmpty { throw SpotError.fault("\(review.summary)\(confirm)") }
                    if new.proof == nil, asking != nil || source.isPublished || source.isFile { throw SpotError.fault("No one signed it, so add it only if you trust where it came from.\n\(confirm)") }
                }
                if let old, !isConfirmed, let account = old.account, let release = old.release {
                    let kept = "Openspot kept the one you have. Run `\(command)` to update it."
                    switch new.proof?.relation(to: release, of: account) {
                    case .next: break
                    case .fork: throw SpotError.fault("\(new.proof?.signer.name ?? "Another account") signed this version, not the account that made the one you have. \(kept)")
                    case .unrelated: throw SpotError.fault("This version does not follow the one you have. \(kept)")
                    case nil: throw SpotError.fault("No one signed this version, not the account that made the one you have. \(kept)")
                    }
                }
                if let old, !isConfirmed {
                    try Self.refuseGrowth(from: old.uses, old.canDo, to: new, confirm: command)
                    let names = Set(paths.map { SpotID(path: $0).name })
                    let changes = BoundChange.lines(of: try SpotsFolder(url: work).scan().scripts.filter { names.contains(SpotID($0.id).name) }, in: folder)
                    if !changes.isEmpty {
                        throw SpotError.fault((changes + ["Openspot kept the one you have. Run `\(command)` to update it."]).joined(separator: "\n"))
                    }
                }
                facts = new
            }
            let entry = Entry(
                source: source.text, commit: commit, paths: paths, hash: facts?.hash, uses: facts?.uses ?? [], canDo: facts?.canDo ?? [], spot: facts?.proof?.last.spot,
                account: facts?.proof?.owner.id, release: facts?.proof?.last.id, revision: try source.revision(in: relayStore(for: source))?.text
            )
            try write(try entries().filter { Set($0.paths).isDisjoint(with: paths) && (landing.folder != nil || $0.source != source.text) } + [entry])
            keepChops(of: facts)
            return old == nil ? entry.addedLine : entry.updatedLine
        }
    }

    public func allow(_ use: SpotUse, for id: String) async throws -> String {
        try await FileLock(beside: url).hold {
            guard let entry = try entries().first(where: { $0.holds(id) }) else {
                throw SpotError.fault("`openspot spot add` did not add \(id), so spots.lock holds no record of it. Add `\(use.rawValue)` to `uses` in its spot.toml.")
            }
            let uses = SpotUse.allCases.filter { entry.uses.contains($0) || $0 == use }
            try record(Entry(source: entry.source, commit: entry.commit, paths: entry.paths, hash: entry.hash, uses: uses, canDo: entry.canDo, spot: entry.spot, account: entry.account, release: entry.release, revision: entry.revision))
            return "Allowed \(entry.name) to use \(use.rawValue).\n"
        }
    }

    private func record(_ entry: Entry) throws {
        try write(try entries().filter { Set($0.paths).isDisjoint(with: entry.paths) } + [entry])
    }

    public func restore(to folder: URL, isConfirmed: Bool = false) async throws -> CommandAnswer {
        try await FileLock(beside: url).hold { try await restoring(to: folder, isConfirmed: isConfirmed) }
    }

    private func restoring(to folder: URL, isConfirmed: Bool) async throws -> CommandAnswer {
        var added = ""
        var faults = ""
        var entries = try entries()
        var changed: [String: Entry] = [:]
        for (index, entry) in entries.enumerated() where !FileManager.default.fileExists(atPath: folder.appendingPathComponent(entry.paths.first ?? "").path) {
            do {
                let found = relaySpot(of: entry)
                guard found != nil || !entry.source.hasPrefix(Self.formerStore) else { throw SpotSource.unlisted }
                let origin = found?.source ?? origin(of: entry)
                var facts: Facts?
                _ = try await origin.add(to: folder, at: entry.commit, base: environment, relay: relayStore(for: origin), network: network, fetch: fetch, account: account, authorize: nil, landing: .add(entry.paths.first), check: { work, paths in
                    let new = try Self.facts(of: paths, in: work, chains: chains(beside: folder))
                    if !isConfirmed, new.hash != entry.hash {
                        try Self.refuseGrowth(from: entry.uses, entry.canDo, to: new, confirm: "openspot spot add --yes")
                    }
                    facts = new
                })
                entries[index] = Entry(
                    source: found?.source.text ?? entry.source, commit: entry.commit, paths: entry.paths, hash: facts?.hash, uses: facts?.uses ?? [], canDo: facts?.canDo ?? [],
                    spot: facts?.proof?.last.spot, account: facts?.proof?.owner.id, release: facts?.proof?.last.id,
                    revision: try origin.revision(in: relayStore(for: origin))?.text
                )
                changed[entry.paths.first ?? entry.source] = entries[index]
                keepChops(of: facts)
                added += entry.addedLine
            } catch {
                faults += "\(entry.name): \((error as? SpotError)?.reason ?? error.localizedDescription)\n"
            }
        }
        if !changed.isEmpty { try write(try self.entries().map { changed[$0.paths.first ?? $0.source] ?? $0 }) }
        if added.isEmpty, faults.isEmpty { added = "Each spot of spots.lock is in the spots folder.\n" }
        return CommandAnswer(output: added, errors: faults, code: faults.isEmpty ? 0 : 1)
    }

    private static func refuseGrowth(from uses: [SpotUse], _ canDo: [String], to new: Facts, confirm: String) throws {
        let added = new.uses.filter { !uses.contains($0) }
        let more = new.added(over: canDo)
        guard !added.isEmpty || !more.isEmpty else { return }
        let head = added.isEmpty ? "This version can do more." : "This version adds: \(added.map(\.rawValue).joined(separator: ", "))."
        throw SpotError.fault(([head] + more + ["Openspot kept the one you have. Run `\(confirm)` to update it."]).joined(separator: "\n"))
    }

    func chains(beside spots: URL) -> KnownChains {
        KnownChains(url: url.deletingLastPathComponent(), spots: spots)
    }

    private static func facts(of paths: [String], in folder: URL, chains: KnownChains) throws -> Facts {
        let spot: SpotPackage?
        let unread: Error?
        do {
            spot = try SpotPackage(paths: paths, in: folder)
            unread = nil
        } catch {
            spot = nil
            unread = error
        }
        let scan = try SpotsFolder(url: folder).scan()
        let names = Set(paths.map { SpotID(path: $0).name })
        let scripts = scan.scripts.filter { script in names.contains(SpotID(script.id).name) }
        let uses = SpotUse.allCases.filter { !SpotUse.free.contains($0) }.filter { use in scripts.contains { $0.uses.contains(use) } }
        let review: Result<SpotCanDo, SpotError>
        do {
            guard let spot else { throw unread ?? SpotError.fault("This file holds no spot.") }
            review = .success(try ReviewSpot(spot: spot, folder: nil).canDo)
        } catch {
            review = .failure(.fault("Cannot review it: \((error as? SpotError)?.reason ?? error.localizedDescription)"))
        }
        let proof = try spot.flatMap { $0.proof == nil ? nil : try $0.checkedProof(by: chains) }
        let digest = try spot.map { SpotDigest($0.files) } ?? SpotDigest(walking: paths, in: folder)
        return Facts(hash: digest.hash, uses: uses, review: review, proof: proof, blobs: spot?.blobs ?? [:])
    }

    private func keepChops(of facts: Facts?) {
        guard let proof = facts?.proof, let blobs = facts?.blobs else { return }
        Proofs(url: url.deletingLastPathComponent()).keepChops(of: proof) { blobs[$0] }
    }

    public func remove(_ id: String, from folder: URL, discard: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }) throws -> Entry {
        try FileLock(beside: url).hold {
            var entries = try entries()
            guard let index = entries.firstIndex(where: { $0.holds(id) }) else {
                throw SpotError.fault("`openspot spot add` did not add \(id), so Openspot leaves it. Move its file to the Trash to remove it.")
            }
            let entry = entries.remove(at: index)
            let shared = Set(entries.flatMap(\.folders))
            let own = entry.folders.subtracting(shared).sorted() + entry.paths.filter { path in shared.contains { path == $0 || path.hasPrefix($0 + "/") } }
            for path in own {
                let file = folder.appendingPathComponent(path)
                if FileManager.default.fileExists(atPath: file.path) { try discard(file) }
            }
            try write(entries)
            return entry
        }
    }

    func relayStore(for source: SpotSource) -> RelayStore? {
        guard case .relay(_, let named) = source, let config else { return nil }
        return RelayStore.all(environment: environment, config: config.read(), servers: servers, keptIn: config.keptStores).first { $0.relay.absoluteString == named }
    }

    func update(of entry: Entry) -> RelaySpot? {
        relayStore(for: origin(of: entry)).flatMap { update(of: entry, in: $0) }
    }

    func relaySpot(of entry: Entry) -> RelaySpot? {
        let origin = origin(of: entry)
        if case .relay(let event, _) = origin, let store = relayStore(for: origin) {
            return update(of: entry, in: store) ?? store.copy.listing(event: event).map { RelaySpot(store: store, listing: $0) }
        }
        guard entry.source.hasPrefix(Self.formerStore), let path = entry.paths.first, let config else { return nil }
        let store = RelayStore.defaultStore(environment: environment, config: config.read(), servers: servers, keptIn: config.keptStores)
        return store.copy.listing(named: path).map { RelaySpot(store: store, listing: $0) }
    }

    func release(of entry: Entry, in installed: SpotProof?) -> Release? {
        guard entry.source.hasPrefix(Self.formerStore) else { return installed?.releases.first { $0.id == entry.release } }
        return relaySpot(of: entry).flatMap { SpotProof(installedIn: $0.folder)?.last }
    }

    func revision(of entry: Entry) -> SpotRevision? {
        guard entry.source.hasPrefix(Self.formerStore) else { return entry.revision.flatMap(SpotRevision.init(text:)) }
        return relaySpot(of: entry)?.readRevision()
    }

    private func update(of entry: Entry, in store: RelayStore) -> RelaySpot? {
        guard let release = entry.release, let account = entry.account, let listing = store.copy.update(of: release, by: account) else { return nil }
        return RelaySpot(store: store, listing: listing)
    }

    func origin(of entry: Entry) -> SpotSource {
        SpotSource(recorded: entry.source, fetched: url.deletingLastPathComponent().appendingPathComponent(StoreSource.fetchedName, isDirectory: true))
    }

    public func meant(_ id: String, by caller: String) -> String {
        guard let entry = (try? entries())?.first(where: { $0.holds(caller) }), let copy = entry.paths.first else { return id }
        let former = SpotID(path: SpotSource.folderName(recorded: entry.source)).name
        let named = SpotID(path: copy).name
        let target = SpotID(id)
        guard former != named, target.name == former else { return id }
        return target.script == former ? named : "\(named)/\(target.script)"
    }

    public func drop(_ id: String) throws {
        try FileLock(beside: url).hold {
            let entries = try entries()
            let kept = entries.filter { !$0.holds(id) }
            if kept.count != entries.count { try write(kept) }
        }
    }

    private func write(_ entries: [Entry]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(entries).write(to: url, options: .atomic)
    }
}
