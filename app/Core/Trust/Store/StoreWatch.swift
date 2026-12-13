import Foundation

@MainActor
final class StoreWatch {
    struct Record: Codable, Equatable {
        var account: String
        var releases: [String: String] = [:]
        var unseen: Set<String> = []
        var updates: Set<String> = []
        var proposed: Set<String>?
    }

    static let pendingEvery: TimeInterval = 900
    static let queueEvery: TimeInterval = 300
    static let storeEvery: TimeInterval = 21_600
    static let leeway: Duration = .seconds(60)

    private let places: AppPlaces
    private let clock: RunClock
    private let account: @MainActor () -> Account
    private let hears: @MainActor () -> Bool
    private let raise: @MainActor (String, String?) -> Void
    private(set) var record: Record?
    private var loop: Task<Void, Never>?

    init(
        places: AppPlaces, clock: RunClock, account: @escaping @MainActor () -> Account, hears: @escaping @MainActor () -> Bool,
        raise: @escaping @MainActor (String, String?) -> Void
    ) {
        self.places = places
        self.clock = clock
        self.account = account
        self.hears = hears
        self.raise = raise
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
            record = nil
            await Self.forget(in: places)
            return nil
        }
        var kept = record
        if kept == nil { kept = await Self.read(in: places) }
        let isFirst = kept?.account != id
        var next = isFirst ? Record(account: id) : kept ?? Record(account: id)
        guard let network = places.network else { return nil }
        let moderation = StoreModeration(store: places.defaultStore(in: places.config.read()), network: network, account: account())
        let hears = hears()
        let read = await Self.read(moderation, places: places, now: now, hearsReleases: hears)
        if let updates = read.updates {
            if !isFirst, !updates.subtracting(next.updates).isEmpty { raise(EventName.storeUpdate, String(updates.count)) }
            next.updates = updates
        }
        if let releases = read.releases {
            var states: [String: String] = [:]
            for release in releases {
                let state = "\(release.version) \(release.word)"
                states[release.spot] = state
                if case .waiting = release.state {
                    next.unseen.remove(release.spot)
                } else if !isFirst, next.releases[release.spot] != state {
                    next.unseen.insert(release.spot)
                    raise(EventName.storeVerdict, release.spot)
                }
            }
            next.releases = states
        }
        if hears, let proposed = read.proposed {
            if let before = next.proposed, !proposed.subtracting(before).isEmpty { raise(EventName.storeRelease, nil) }
            next.proposed = proposed
        } else if !hears {
            next.proposed = nil
        }
        if next != kept { await Self.write(next, in: places) }
        record = next
        let isPending = next.releases.values.contains { $0.hasSuffix(" waiting") }
        let every = min(isPending ? Self.pendingEvery : Self.storeEvery, hears ? Self.queueEvery : Self.storeEvery)
        return now.addingTimeInterval(every)
    }

    private struct Read: Sendable {
        var updates: Set<String>?
        var releases: [OwnRelease]?
        var proposed: Set<String>?
    }

    @concurrent
    private nonisolated static func read(_ moderation: StoreModeration, places: AppPlaces, now: Date, hearsReleases: Bool) async -> Read {
        let refresh = await places.refreshStores(now: now)
        let updates = refresh.failure == nil ? SpotUpdate(places: places).readUpdates() : nil
        let releases = try? await moderation.mine()
        let proposed = hearsReleases ? try? await moderation.proposed() : nil
        return Read(updates: updates, releases: releases, proposed: proposed)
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
