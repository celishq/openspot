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

    public static func profile(of record: AccountRecord) throws -> (profile: NostrEvent, account: [NostrEvent]) {
        guard let handle = record.handle else { throw SpotError.fault("This account has no handle yet.") }
        let chain = try record.chain()
        let content = String(decoding: try JSONSerialization.data(withJSONObject: ["name": handle]), as: UTF8.self)
        let profile = try NostrEvent.sign(kind: kind, tags: [[AccountChain.accountTag, chain.id]], content: content, by: record.key)
        return (profile, chain.events)
    }

    public func claim(_ record: AccountRecord) async throws {
        let (profile, account) = try Self.profile(of: record)
        let body = "{\"profile\":\(profile.line),\"account\":[\(account.map(\.line).joined(separator: ","))]}"
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        switch await fetch.answer("\(base)/handles", method: "POST", headers: ["Content-Type": "application/json"], body: body, in: session) {
        case .answered(let status, _, _, _) where (200..<300).contains(status): return
        case .answered(409, _, _, _): throw SpotError.fault("Another account has @\(record.handle ?? ""). Pick another handle in Settings › Account.")
        case .answered(429, _, _, _): throw SpotError.fault("A handle can change once in 30 days. Try again later.")
        case .answered(let status, _, _, _): throw SpotError.fault("\(base) did not keep your handle. It answered \(status).")
        case .failed: return
        }
    }

    public func handle(of account: String) async -> String? {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        guard case .answered(200, _, _, let body) = await fetch.answer("\(base)/ids/\(account)", method: "GET", headers: [:], body: nil, in: session),
              let object = try? JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any] else { return nil }
        return (object["handle"] as? String).flatMap { AccountHandle($0)?.text }
    }
}
