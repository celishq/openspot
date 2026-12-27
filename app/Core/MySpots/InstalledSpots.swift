import Foundation

public struct InstalledSpots: Sendable {
    let lock: SpotLock
    let spots: URL
    let trash: @Sendable (URL) throws -> Void
    let now: @Sendable () -> Date

    public init(places: AppPlaces, clock: RunClock = RunClock()) {
        lock = places.lock
        spots = places.spots.url
        trash = places.trash
        now = clock.now
    }

    public static func state(of entry: SpotLock.Entry, in spots: URL, lock: SpotLock) -> (state: SpotCopy, revision: SpotRevision)? {
        guard let revision = lock.revision(of: entry), let path = entry.paths.first else { return nil }
        let kept = try? SpotRevisions.kept.files(of: spots.appendingPathComponent(path))
        let isWhole = kept.map { kept in lock.release(of: entry, in: kept.proof).map { kept.files.isCopy(of: $0.files) } ?? (SpotRevision.hash(of: kept.files) == revision.hash) } ?? false
        guard isWhole else { return (.edited, revision) }
        return (lock.update(of: entry) == nil ? .same : .update, revision)
    }

    func update(_ id: String?, isConfirmed: Bool, reviewed: ReviewedFiles? = nil, seen: [String: String]? = nil) async throws -> String {
        guard let id else { return try await update(ids: updatable().map { SpotID(path: $0.paths.first ?? $0.source).name }, isConfirmed: isConfirmed, seen: seen) }
        let entry = try entry(id)
        let name = name(of: entry)
        let state = Self.state(of: entry, in: spots, lock: lock)?.state
        if let seen, state == .update, seen[id] != offer(of: entry) { return changed(name) }
        switch state {
        case nil, .missing, .core:
            throw SpotError.failed(1, "\(name) did not come from a store, so it takes no update.")
        case .edited:
            throw SpotError.failed(1, "\(name) is edited, so it takes no update. Run `openspot store revert \(id)` to replace it with the version of its store.")
        case .same:
            return "\(name) is up to date.\n"
        case .update:
            return try await take(entry, named: name, isConfirmed: isConfirmed, command: "openspot store update \(id) --yes", reviewed: reviewed)
        }
    }

    func revert(_ id: String, isConfirmed: Bool, reviewed: ReviewedFiles? = nil) async throws -> String {
        let entry = try entry(id)
        let name = name(of: entry)
        guard Self.state(of: entry, in: spots, lock: lock)?.state == .edited else { return "\(name) has no edit to revert.\n" }
        guard let release = lock.relaySpot(of: entry), let path = entry.paths.first else {
            throw SpotError.failed(1, "Openspot cannot find the store of \(name), so it kept your edit.")
        }
        _ = try await lock.add(
            release.source, to: spots, isConfirmed: isConfirmed, landing: .revert(path, of: entry.source, command: "openspot store revert \(id) --yes"),
            reviewed: reviewed, discard: trash
        )
        return "Reverted \(name) to its version of \(try day(of: release.folder)). Your edited copy is in the Trash.\n"
    }

    public func fetch(_ id: String) async throws {
        try await lock.relaySpot(of: try entry(id))?.fetch(network: lock.network)
    }

    public func readOffers() -> [String: String] {
        var offers: [String: String] = [:]
        for entry in (try? updatable()) ?? [] {
            offers[SpotID(path: entry.paths.first ?? entry.source).name] = offer(of: entry)
        }
        return offers
    }

    public func powers(_ id: String) throws -> [String] {
        let entry = try entry(id)
        guard let source = offered(entry) else { return [] }
        let review = try ReviewSpot(
            spot: SpotPackage(paths: [source.lastPathComponent], in: source.deletingLastPathComponent()),
            folder: nil
        )
        let added = review.uses.filter { !entry.uses.contains($0) }
        return (added.isEmpty ? [] : ["Uses \(added.map(\.rawValue).joined(separator: ", "))"]) + review.canDo.added(over: entry.canDo)
    }

    func readReviewed(_ id: String) throws -> ReviewedFiles? {
        try offered(try entry(id)).map { try ReviewedFiles(SpotPackage(contentsOf: $0)) }
    }

    public func name(of id: String) throws -> String {
        name(of: try entry(id))
    }

    public func readUpdates() -> Set<String> {
        Set(readOffers().keys)
    }

    @discardableResult
    public func takeEachWithNoNewPower() async -> Bool {
        let before = try? lock.entries()
        for entry in (try? updatable()) ?? [] {
            _ = try? await take(entry, named: name(of: entry), isConfirmed: false, command: "")
        }
        return (try? lock.entries()) != before
    }

    func update(ids: [String], isConfirmed: Bool = false, seen: [String: String]? = nil) async throws -> String {
        var said = ""
        var faults = ""
        for id in ids {
            do {
                said += try await update(id, isConfirmed: isConfirmed, seen: seen)
            } catch let fault as ServerFault {
                faults += "Openspot did not update \((try? name(of: id)) ?? id). \(fault.errorDescription ?? "")\n"
            } catch {
                said += try isWaiting(id) ? "\(name(of: id)) waits for your yes. Run `openspot store update \(id)` to see what it adds.\n" : "\(SpotError.reason(of: error))\n"
            }
        }
        if !faults.isEmpty { throw ServerFault.other((said + faults).trimmingCharacters(in: .newlines)) }
        return said.isEmpty ? "Each spot is up to date.\n" : said
    }

    private func isWaiting(_ id: String) throws -> Bool {
        try updatable().contains { $0.holds(id) }
    }

    private func updatable() throws -> [SpotLock.Entry] {
        try lock.entries().filter { Self.state(of: $0, in: spots, lock: lock)?.state == .update }
    }

    private func changed(_ name: String) -> String {
        "\(name) changed after you looked at it, so Openspot left it. Open the Store again to see it.\n"
    }

    private func offer(of entry: SpotLock.Entry) -> String? {
        lock.update(of: entry)?.source.text
    }

    private func offered(_ entry: SpotLock.Entry) -> URL? {
        lock.relaySpot(of: entry)?.find()
    }

    private func take(_ entry: SpotLock.Entry, named name: String, isConfirmed: Bool, command: String, reviewed: ReviewedFiles? = nil) async throws -> String {
        guard let offered = lock.update(of: entry), let source = offered.find(), let path = entry.paths.first else { return "" }
        _ = try await lock.add(
            offered.source, to: spots, isConfirmed: isConfirmed, landing: .update(path, of: entry.source, command: command), reviewed: reviewed, discard: trash
        )
        return "Updated \(name) to its version of \(try day(of: source)).\n"
    }

    private func day(of source: URL) throws -> String {
        try SpotRevision(of: source).day(now: now())
    }

    private func entry(_ id: String) throws -> SpotLock.Entry {
        guard let entry = try lock.entries().first(where: { $0.holds(id) }) else {
            throw SpotError.failed(1, "`\(id)` did not come from a store, so it takes no update. Run `openspot store list` to see each spot.")
        }
        return entry
    }

    private func name(of entry: SpotLock.Entry) -> String {
        let path = entry.paths.first ?? ""
        let found = ((try? SpotsFolder(url: spots).scan())?.files ?? []).first { $0.spots.first?.url.deletingLastPathComponent().lastPathComponent == path }
        return found?.spots.first?.name ?? entry.name
    }
}
