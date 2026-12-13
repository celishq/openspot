import Foundation

@MainActor
final class StoreWatch {
    struct Record: Codable, Equatable {
        var account: String
        var releases = Seen<OwnRelease>()
        var unseen: Set<String> = []
        var updates = Seen<String>()
        var proposals = Seen<String>()
    }

    static let pendingEvery: TimeInterval = 900
    static let queueEvery: TimeInterval = 300
    static let storeEvery: TimeInterval = 21_600
    static let leeway: Duration = .seconds(60)

    private let places: AppPlaces
    private let clock: RunClock
    private let account: @MainActor () -> Account
    private let hearsProposals: @MainActor () -> Bool
    private let raise: @MainActor (String, String?) -> Void
    private let changed: @MainActor () -> Void
    private(set) var record: Record?
    private(set) var releases: [String: OwnRelease] = [:]
    private var loop: Task<Void, Never>?

    init(
        places: AppPlaces, clock: RunClock, account: @escaping @MainActor () -> Account, hearsProposals: @escaping @MainActor () -> Bool,
        raise: @escaping @MainActor (String, String?) -> Void, changed: @escaping @MainActor () -> Void = {}
    ) {
        self.places = places
        self.clock = clock
        self.account = account
        self.hearsProposals = hearsProposals
        self.raise = raise
        self.changed = changed
    }

    nonisolated static func file(in places: AppPlaces) -> URL {
        places.config.keptStores.appendingPathComponent(".watch.json")
    }

    var unseen: Set<String> {
        record?.unseen ?? []
    }

    func wake() {
        loop?.cancel()
        loop = Task { [weak self] in await self?.run() }
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    func see(_ spot: String) {
        guard var next = record, next.unseen.remove(spot) != nil else { return }
        record = next
        Self.keep(next, in: places)
    }

    private func run() async {
        while !Task.isCancelled {
            guard let due = await check(), !Task.isCancelled else { return }
            do { try await clock.sleep(until: due, leeway: Self.leeway) } catch { return }
        }
    }

    func check() async -> Date? {
        let now = clock.now()
        let places = places
        guard let id = await Self.accountID(of: places) else {
            take(nil)
            await Self.forget(in: places)
            return nil
        }
        var kept = record
        if kept == nil { kept = await Self.read(in: places) }
        var next = kept?.account == id ? kept ?? Record(account: id) : Record(account: id)
        guard let network = places.network else { return nil }
        let store = places.defaultStore(in: places.config.read())
        let account = account()
        let hears = hearsProposals()
        let read = await Self.read(
            OwnReleases(store: store, network: network, account: account), StoreModeration(store: store, network: network, account: account),
            places: places, now: now, readsProposals: hears
        )
        if let updates = read.updates, !next.updates.take(updates).isEmpty { raise(EventName.storeUpdate, String(updates.count)) }
        if let releases = read.releases {
            for release in next.releases.take(Set(releases)) where release.status != .waiting {
                next.unseen.insert(release.spot)
                raise(EventName.storeVerdict, release.spot)
            }
            next.unseen.subtract(releases.filter { $0.status == .waiting }.map(\.spot))
        }
        if !hears {
            next.proposals = Seen()
        } else if let proposals = read.proposals, !next.proposals.take(proposals).isEmpty {
            raise(EventName.storeProposal, nil)
        }
        if next != kept { await Self.write(next, in: places) }
        take(next)
        let isPending = releases.values.contains { $0.status == .waiting }
        return now.addingTimeInterval(min(isPending ? Self.pendingEvery : Self.storeEvery, hears ? Self.queueEvery : Self.storeEvery))
    }

    private func take(_ next: Record?) {
        let before = (releases, record?.unseen)
        record = next
        releases = Dictionary((next?.releases.items ?? []).map { ($0.spot, $0) }) { first, _ in first }
        if before != (releases, record?.unseen) { changed() }
    }

    private struct Read: Sendable {
        var updates: Set<String>?
        var releases: [OwnRelease]?
        var proposals: Set<String>?
    }

    @concurrent
    private nonisolated static func read(_ own: OwnReleases, _ moderation: StoreModeration, places: AppPlaces, now: Date, readsProposals: Bool) async -> Read {
        let refresh = await places.refreshStores(now: now)
        let updates = refresh.failure == nil ? SpotUpdate(places: places).readUpdates() : nil
        let releases = try? await own.read()
        let proposals = readsProposals ? try? await moderation.proposed() : nil
        return Read(updates: updates, releases: releases, proposals: proposals)
    }

    @concurrent
    private nonisolated static func accountID(of places: AppPlaces) async -> String? {
        (try? places.account.record()).flatMap { $0 }.map { $0.key.publicKey }
    }

    @concurrent
    private nonisolated static func read(in places: AppPlaces) async -> Record? {
        readRecord(in: places)
    }

    nonisolated static func readRecord(in places: AppPlaces) -> Record? {
        (try? Data(contentsOf: file(in: places))).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
    }

    @concurrent
    private nonisolated static func write(_ record: Record, in places: AppPlaces) async {
        let file = file(in: places)
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(record).write(to: file, options: .atomic)
    }

    private static func keep(_ record: Record, in places: AppPlaces) {
        Task { await write(record, in: places) }
    }

    @concurrent
    private nonisolated static func forget(in places: AppPlaces) async {
        try? FileManager.default.removeItem(at: file(in: places))
    }
}
