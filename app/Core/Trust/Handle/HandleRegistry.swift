import Foundation

public struct HandleRegistry: Sendable {
    public enum Answer: Equatable, Sendable {
        case entry(handle: String, chain: AccountChain?)
        case none
        case unreachable
    }

    public struct NoAnswer: Error, Sendable {
        public let domain: String
    }

    public static let standard = "openspot.sh"
    public static let local = "localhost:8789"
    public static let wait: TimeInterval = 10
    static let kind = 0

    public let domain: String
    let fetch: Fetch

    public init(domain: String, fetch: Fetch = Fetch(wait: wait)) {
        self.domain = domain
        self.fetch = fetch
    }

    var origin: String {
        (AccountHandle.isLocal(domain) ? "http://" : "https://") + domain
    }

    public func entry(named name: String) async -> Answer {
        await ask("name=\(name)")
    }

    public func entry(ofAccount id: String) async -> Answer {
        await ask("account=\(id)")
    }

    public static func profile(of record: AccountRecord, chains: KnownChains? = nil) throws -> (profile: NostrEvent, account: [NostrEvent]) {
        guard let handle = record.handle.flatMap({ AccountHandle($0) }) else { throw SpotError.fault("This account has no handle yet.") }
        let chain = try record.chain(known: chains)
        let content = String(decoding: try JSONSerialization.data(withJSONObject: ["name": handle.name]), as: UTF8.self)
        let profile = try NostrEvent.sign(kind: kind, tags: [[AccountChain.accountTag, chain.id]], content: content, by: record.key)
        return (profile, chain.events)
    }

    public func reserve(_ record: AccountRecord, chains: KnownChains? = nil) async throws {
        let (profile, account) = try Self.profile(of: record, chains: chains)
        let name = AccountHandle(record.handle ?? "")?.name ?? ""
        let body = "{\"profile\":\(profile.line),\"account\":[\(account.map(\.line).joined(separator: ","))]}"
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await fetch.answer("\(origin)/handles", method: "POST", headers: ["Content-Type": "application/json"], body: body, in: session) {
        case .answered(let status, _, _, _) where (200..<300).contains(status): return
        case .answered(409, _, _, _): throw SpotError.fault("Another account has \(name) on \(domain). Pick another handle.")
        case .answered(429, _, _, _): throw SpotError.fault("A handle on \(domain) can change once in 30 days. Try again later.")
        case .answered(403, _, _, _): throw SpotError.fault("\(domain) keeps \(name) back. Pick another handle.")
        case .answered(404, _, _, _), .answered(405, _, _, _): throw SpotError.fault("\(domain) takes no reservations. Reserve your handle on its own site.")
        case .answered(let status, _, _, _): throw SpotError.fault("\(domain) did not reserve your handle. It answered \(status). Try again later.")
        case .failed: throw NoAnswer(domain: domain)
        }
    }

    private func ask(_ query: String) async -> Answer {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        let answer = await fetch.answer("\(origin)/.well-known/nostr.json?\(query)", method: "GET", headers: [:], body: nil, in: session)
        if case .answered(404, _, _, _) = answer { return .none }
        guard case .answered(200, _, _, let body) = answer,
              let object = try? JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any],
              let (name, key) = (object["names"] as? [String: String])?.first,
              let handle = AccountHandle(name, domain: domain) else { return .unreachable }
        let events = ((object["accounts"] as? [String: Any])?[name] as? [Any])?.compactMap { event in
            (try? JSONSerialization.data(withJSONObject: event)).flatMap { try? NostrEvent(line: String(decoding: $0, as: UTF8.self)) }
        }
        let chain = events.flatMap { try? AccountChain(events: $0) }.flatMap { $0.keys.last == key ? $0 : nil }
        return .entry(handle: handle.text, chain: chain)
    }
}
