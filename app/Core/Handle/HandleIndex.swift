import Foundation

public struct HandleIndex: Sendable {
    public static let standard = "https://openspot.sh"
    static let kind = 0

    public let base: String
    public let fetch: Fetch

    public init(base: String = Self.standard, fetch: Fetch = Fetch(wait: 10)) {
        self.base = base
        self.fetch = fetch
    }

    public static func profile(of record: AccountRecord, chains: KnownChains? = nil) throws -> (profile: NostrEvent, account: [NostrEvent]) {
        guard let handle = record.handle else { throw SpotError.fault("This account has no handle yet.") }
        let chain = try record.chain(known: chains)
        let content = String(decoding: try JSONSerialization.data(withJSONObject: ["name": handle]), as: UTF8.self)
        let profile = try NostrEvent.sign(kind: kind, tags: [[AccountChain.accountTag, chain.id]], content: content, by: record.key)
        return (profile, chain.events)
    }

    @discardableResult
    public func claim(_ record: AccountRecord, chains: KnownChains? = nil) async throws -> Bool {
        let (profile, account) = try Self.profile(of: record, chains: chains)
        let body = "{\"profile\":\(profile.line),\"account\":[\(account.map(\.line).joined(separator: ","))]}"
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await fetch.answer("\(base)/handles", method: "POST", headers: ["Content-Type": "application/json"], body: body, in: session) {
        case .answered(let status, _, _, _) where (200..<300).contains(status): return true
        case .answered(409, _, _, _): throw SpotError.fault("Another account has @\(record.handle ?? ""). Pick another handle.")
        case .answered(429, _, _, _): throw SpotError.fault("A handle can change once in 30 days. Try again later.")
        case .answered(let status, _, _, _): throw SpotError.fault("\(base) did not keep your handle. It answered \(status).")
        case .failed: return false
        }
    }

    public func handle(of account: String) async -> String? {
        await lookup(account)?.handle
    }

    public func lookup(_ account: String) async -> (handle: String?, chain: AccountChain?)? {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        let answer = await fetch.answer("\(base)/ids/\(account)", method: "GET", headers: [:], body: nil, in: session)
        if case .answered(404, _, _, _) = answer { return (nil, nil) }
        guard case .answered(200, _, _, let body) = answer,
              let object = try? JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any] else { return nil }
        let events = (object["account"] as? [Any])?.compactMap { event in
            (try? JSONSerialization.data(withJSONObject: event)).flatMap { try? NostrEvent(line: String(decoding: $0, as: UTF8.self)) }
        }
        let chain = events.flatMap { try? AccountChain(events: $0) }.flatMap { $0.id == account ? $0 : nil }
        return ((object["handle"] as? String).flatMap { AccountHandle($0)?.text }, chain)
    }
}
