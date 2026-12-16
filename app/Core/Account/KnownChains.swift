import Foundation

public struct KnownChains: Sendable {
    static let fileName = "chain.jsonl"

    public let url: URL
    public let spots: URL?

    public init(url: URL, spots: URL?) {
        self.url = url
        self.spots = spots
    }

    public func read(_ account: String) -> AccountChain? {
        guard let text = try? String(contentsOf: file(of: account), encoding: .utf8) else { return nil }
        return try? AccountChain(events: text.split(separator: "\n").map { try NostrEvent(line: String($0)) })
    }

    public func keep(_ chain: AccountChain) throws {
        let file = file(of: chain.id)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(chain.events.map { $0.line + "\n" }.joined().utf8).write(to: file, options: .atomic)
    }

    public func newest(_ chain: AccountChain) throws -> AccountChain {
        let kept = read(chain.id)
        var newest = kept ?? chain
        for other in readProofs().flatMap(\.accounts).filter({ $0.id == chain.id }) + [chain] where other.holds(newest) {
            newest = other
        }
        if newest != kept { try? keep(newest) }
        guard newest.holds(chain) else {
            throw SpotError.fault("An account of this spot replaced its key in another way than the one this Mac knows, so Openspot does not trust it.")
        }
        return newest
    }

    public func every(of account: String) -> [AccountChain] {
        (read(account).map { [$0] } ?? []) + readProofs().flatMap(\.accounts).filter { $0.id == account }
    }

    public func lastReleases(of account: String) -> [String] {
        let found = readProofs().compactMap { proof in proof.releases.last { $0.account == account }?.id }
        return Array(Set(found)).sorted()
    }

    private func readProofs() -> [SpotProof] {
        let roots = spots.map { spots in (try? FileManager.default.contentsOfDirectory(atPath: spots.path))?.map { spots.appendingPathComponent($0) } ?? [] } ?? []
        let installed = roots.compactMap { SpotProof(installedIn: $0) }
        let accounts = (try? FileManager.default.contentsOfDirectory(atPath: url.appendingPathComponent(Proofs.accountsName).path)) ?? []
        return installed + accounts.flatMap { Proofs(url: url).read(of: $0) }
    }

    private func file(of account: String) -> URL {
        Proofs(url: url).account(account).appendingPathComponent(Self.fileName)
    }
}
