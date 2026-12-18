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
    private let signIn: SignInPolicy
    nonisolated(unsafe) private weak var runs: SpotRuns?
    private let session = Mutex<URLSession?>(nil)

    init(spot: Spot, cache: SpotCache, fetch: Fetch = Fetch(), locale: Locale = .autoupdatingCurrent, runs: SpotRuns? = nil, clock: RunClock = RunClock(), signIn: SignInPolicy? = nil) {
        self.clock = clock
        self.signIn = signIn ?? SignInPolicy(caller: spot, account: nil)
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
        if let refused = noteUse() { return .failed(.refused, refused) }
        return await fetching.answer(url, method: method, headers: headers, body: body, in: kept(), limit: Fetch.mostLimit, authorize: authorize ? signIn : nil)
    }

    func send(_ address: String, word: String, inputs: [TextBlock.Field], authorize: Bool) async -> RemoteSpotCall.Exchange {
        guard let remote = RemoteSpot(text: address) else {
            return RemoteSpotCall.Exchange(line: nil, frame: .failure(.failed(1, "\(address) is no address of a spot on a server, such as https://example.com/spots/cities.")), cause: FetchAnswer.Cause.refused.rawValue)
        }
        _ = noteUse()
        let call = RemoteSpotCall(caller: spot, remote: remote, message: Message(word, inputs: inputs), signIn: authorize ? signIn : nil)
        return await call.exchange(through: fetching, in: kept(), limit: fetching.wait)
    }

    private func noteUse() -> String? {
        guard let use = Fetch.use else { return nil }
        guard spot.uses.contains(.network) else {
            let refusal = UseRefusal(spot: spot, call: use)
            tell { $0.refused(refusal) }
            return refusal.lines.trimmingCharacters(in: .newlines)
        }
        tell { [spot] in $0.used(use, by: spot) }
        return nil
    }

    private func kept() -> URLSession {
        session.withLock { kept in
            if let kept { return kept }
            let made = fetching.session()
            kept = made
            return made
        }
    }

    private func tell(_ change: @escaping @MainActor @Sendable (SpotRuns) -> Void) {
        let runs = runs
        Task { @MainActor in runs.map(change) }
    }
}
