import Foundation

@MainActor
final class StoreWatch {
    struct Record: Codable, Equatable {
        var account: String
        var releases = Seen<OwnRelease>()
        var unseen: Set<SpotListing> = []
        var updates = Seen<String>()
        var proposals = Seen<String>()
        var removals: StoreRemovals?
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
    private(set) var releases: [SpotListing: OwnRelease] = [:]
    private var loop: Task<Void, Never>?
    private var hearing: Task<Void, Never>?
    private var keeping: Task<Void, Never>?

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

    var removals: StoreRemovals {
        record?.removals ?? StoreRemovals()
    }

    var unseen: Set<SpotListing> {
        record?.unseen ?? []
    }

    func wake() {
        if hearing == nil {
            hearing = Task { [weak self, published = places.published.beats()] in
                for await _ in published { self?.wake() }
            }
        }
        loop?.cancel()
        loop = Task { [weak self] in await self?.run() }
    }

    func stop() {
        loop?.cancel()
        loop = nil
        hearing?.cancel()
        hearing = nil
    }

    isolated deinit {
        stop()
    }

    func see(_ listing: SpotListing) {
        guard var next = record, next.unseen.remove(listing) != nil else { return }
        record = next
        _ = keep(next)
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
            guard !Task.isCancelled else { return nil }
            take(nil)
            await keeping?.value
            await Self.forget(in: places)
            return nil
        }
        let kept = record == nil ? await Self.read(in: places) : nil
        guard let network = places.network else { return nil }
        let store = places.defaultStore(in: places.config.read())
        let account = account()
        let hears = hearsProposals()
        let read = await Self.read(network.relay(store.relay), by: account, places: places, now: now)
        guard !Task.isCancelled else { return nil }
        let last = record ?? kept
        var next = last.flatMap { $0.account == id ? $0 : nil } ?? Record(account: id)
        if let updates = read.updates, !next.updates.take(updates).isEmpty { raise(EventName.storeUpdate, String(updates.count)) }
        if let releases = read.releases {
            for release in next.releases.take(Set(releases)) where release.status != .waiting {
                next.unseen.insert(release.listing)
                raise(EventName.storeVerdict, release.spot)
            }
            next.unseen.subtract(releases.filter { $0.status == .waiting }.map(\.listing))
        }
        if let removals = read.removals { next.removals = removals }
        if !hears {
            next.proposals = Seen()
        } else if let proposals = read.proposals, !next.proposals.take(proposals).isEmpty {
            raise(EventName.storeProposal, nil)
        }
        take(next)
        if next != last { await keep(next).value }
        let isPending = releases.values.contains { $0.status == .waiting }
        return now.addingTimeInterval(min(isPending ? Self.pendingEvery : Self.storeEvery, hears ? Self.queueEvery : Self.storeEvery))
    }

    private func take(_ next: Record?) {
        let before = (releases, record?.unseen, record?.removals)
        record = next
        releases = Dictionary((next?.releases.items ?? []).map { ($0.listing, $0) }) { first, _ in first }
        if before != (releases, record?.unseen, record?.removals) { changed() }
    }

    private struct Read: Sendable {
        var updates: Set<String>?
        var releases: [OwnRelease]?
        var proposals: Set<String>?
        var removals: StoreRemovals?
    }

    @concurrent
    private nonisolated static func read(_ relay: Relay, by account: Account, places: AppPlaces, now: Date) async -> Read {
        let failure = await places.refreshStores(now: now)
        let updates = failure == nil ? InstalledSpots(places: places).readUpdates() : nil
        guard let key = try? account.signInKey(), let id = try? account.status().id, let ledger = try? await StoreLedger.read(from: relay, signedIn: RelaySignIn(key: key)) else {
            return Read(updates: updates)
        }
        return Read(updates: updates, releases: ledger.own(of: id, signedBy: key.publicKey), proposals: Set(ledger.proposed.map(\.id)), removals: ledger.removals(by: key.publicKey))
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

    private func keep(_ record: Record) -> Task<Void, Never> {
        let task = Task { [places, keeping] in
            await keeping?.value
            await Self.write(record, in: places)
        }
        keeping = task
        return task
    }

    @concurrent
    private nonisolated static func forget(in places: AppPlaces) async {
        try? FileManager.default.removeItem(at: file(in: places))
    }
}
