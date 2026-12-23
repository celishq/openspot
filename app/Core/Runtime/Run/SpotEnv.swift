import Foundation
import Synchronization

final class SpotEnv: Sendable {
    struct Kept: Equatable, Sendable {
        let value: String
        let age: Int
    }

    let spot: Spot
    private let cache: SpotCache
    private let fetching: Fetch
    private let locale: Locale
    private let clock: RunClock
    private let authorization: Authorization
    nonisolated(unsafe) private weak var runs: SpotRuns?
    private let session = Mutex<URLSession?>(nil)

    init(spot: Spot, cache: SpotCache, fetch: Fetch = Fetch(), locale: Locale = .autoupdatingCurrent, runs: SpotRuns? = nil, clock: RunClock = RunClock(), authorization: Authorization? = nil) {
        self.clock = clock
        self.authorization = authorization ?? Authorization(caller: spot, account: nil, servers: fetch.choice)
        self.spot = spot
        self.cache = cache
        fetching = fetch
        self.locale = locale
        self.runs = runs
    }

    deinit {
        session.withLock { $0?.finishTasksAndInvalidate() }
    }

    var mac: [String: String] {
        let tag = (locale.identifier.split(separator: "@").first.map(String.init) ?? "en-US").replacingOccurrences(of: "_", with: "-")
        return ["locale": tag, "currency": locale.currency?.identifier ?? "USD"]
    }

    private var owner: String {
        spot.dataName ?? spot.id
    }

    func read(_ name: String) -> Kept? {
        let entry = cache.read(name, of: owner)
        let now = clock.now()
        if let age = spot.triggers.fills[name], entry.map({ now.timeIntervalSince($0.saved) >= age }) ?? true {
            tell { [id = spot.id] in $0.fill(name, of: id) }
        }
        return entry.map { Kept(value: $0.value, age: Int(now.timeIntervalSince($0.saved).rounded(.down))) }
    }

    func keep(_ value: String, as name: String) throws(SpotCache.Failure) {
        guard try cache.keep(value, as: name, of: owner, at: clock.now()) else { return }
        tell { [id = spot.id] in $0.cacheChanged(id) }
    }

    func fetch(_ url: String, method: String, headers: [String: String], body: String?, authorize: Bool = false) async -> FetchAnswer {
        if let use = Fetch.use, !spot.uses.contains(.network) {
            let refusal = UseRefusal(spot: spot, call: use)
            tell { $0.refused(refusal) }
            return .failed(.refused, refusal.lines.trimmingCharacters(in: .newlines))
        }
        if let host = URL(string: url)?.host(), let refusal = spot.siteRefusal(host) {
            return .failed(.refused, refusal)
        }
        if let use = Fetch.use { tell { [spot] in $0.used(use, by: spot) } }
        let session = session.withLock { kept in
            if let kept { return kept }
            let made = fetching.session()
            kept = made
            return made
        }
        let declared = URL(string: url)
        let reached = declared.map(fetching.choice.reached)?.absoluteString ?? url
        return await fetching.answer(reached, method: method, headers: headers, body: body, in: session, limit: Fetch.mostLimit, authorize: authorize ? authorization : nil, declared: declared, within: spot.sites(of: .network))
    }

    private func tell(_ change: @escaping @MainActor @Sendable (SpotRuns) -> Void) {
        let runs = runs
        Task { @MainActor in runs.map(change) }
    }
}
