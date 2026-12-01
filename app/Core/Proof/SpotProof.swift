import Foundation

public struct SpotProof: Equatable, Sendable {
    public struct Verdict: Equatable, Sendable {
        public let account: AccountChain
        public let release: Release
        public let version: Int
        public let fork: Release?

        public var author: Author {
            Author(account: account.id, handle: release.handle, chop: .plain)
        }

        public var forkAuthor: Author? {
            fork.map { Author(account: $0.account, handle: $0.handle, chop: .plain) }
        }

        public var lines: [String] {
            let day = Date(timeIntervalSince1970: TimeInterval(release.event.createdAt)).formatted(.iso8601.year().month().day().dateSeparator(.dash))
            return ["Signed by \(author.name), account \(account.id)", "Version \(version) of \(release.spot), \(day)"]
                + (fork.map { ["Forked from \(forkAuthor?.name ?? "") Version \($0.version)"] } ?? [])
        }
    }

    public enum Relation: Sendable {
        case next, fork, unrelated
    }

    public static let folder = ".openspot"
    public static let fileName = "proof.jsonl"
    public static let blobsName = "blobs"

    public let accounts: [AccountChain]
    public let releases: [Release]

    public init(accounts: [AccountChain], releases: [Release]) throws {
        guard let first = releases.first else { throw SpotError.fault("The proof holds no release.") }
        for (index, release) in releases.enumerated() {
            guard release.spot == first.spot else { throw SpotError.fault("The proof holds releases of two spots.") }
            guard release.parent == (index == 0 ? nil : releases[index - 1].id) else {
                throw SpotError.fault("A release of the proof does not follow the one before it.")
            }
            guard let account = accounts.first(where: { $0.id == release.account }), let place = account.place(of: release.event.publicKey) else {
                throw SpotError.fault("A release is signed by a key that its account does not hold.")
            }
            guard release.version == releases[...index].filter({ $0.account == release.account }).count else {
                throw SpotError.fault("A release gives a version that does not match the releases before it.")
            }
            if place < account.keys.count - 1, !releases[(index + 1)...].contains(where: { later in
                later.account == release.account && (account.place(of: later.event.publicKey) ?? 0) > place
            }) {
                throw SpotError.fault("A release is signed by a key that its account replaced, and no later release vouches for it.")
            }
        }
        self.accounts = accounts
        self.releases = releases
    }

    public init(text: String) throws {
        var accountEvents: [String: [NostrEvent]] = [:]
        var order: [String] = []
        var releases: [Release] = []
        for line in text.split(separator: "\n") where !line.trimmingCharacters(in: .whitespaces).isEmpty {
            let event = try NostrEvent(line: String(line))
            switch event.kind {
            case AccountChain.kind:
                let account = AccountChain.account(of: event)
                if accountEvents[account] == nil { order.append(account) }
                accountEvents[account, default: []].append(event)
            case Release.kind:
                releases.append(try Release(event: event))
            default:
                throw SpotError.fault("The proof holds an event of kind \(event.kind), which Openspot does not read.")
            }
        }
        try self.init(accounts: try order.map { try AccountChain(events: accountEvents[$0] ?? []) }, releases: releases)
    }

    public init?(installedIn folder: URL) {
        let file = folder.appendingPathComponent(Self.folder).appendingPathComponent(Self.fileName)
        guard let text = try? String(contentsOf: file, encoding: .utf8), let proof = try? SpotProof(text: text) else { return nil }
        self = proof
    }

    public var hashes: Set<String> {
        Set(releases.flatMap { $0.files.map(\.hash) })
    }

    public var text: String {
        (accounts.flatMap(\.events) + releases.map(\.event)).map { $0.line + "\n" }.joined()
    }

    public var last: Release {
        releases[releases.count - 1]
    }

    public func check(_ files: [Release.File]) throws -> Verdict {
        let named = last.files
        let found = Set(files)
        if let missing = named.subtracting(found).map(\.path).sorted().first, !found.contains(where: { $0.path == missing }) {
            throw SpotError.fault("\(missing) is missing, so this is not the spot that was signed.")
        }
        if let changed = found.subtracting(named).map(\.path).sorted().first {
            let word = named.contains(where: { $0.path == changed }) ? "changed" : "was added"
            throw SpotError.fault("\(changed) \(word) after the spot was signed.")
        }
        let owner = last.account
        guard let account = accounts.first(where: { $0.id == owner }) else { throw SpotError.fault("The proof holds no account of its last release.") }
        let firstOwn = releases.firstIndex { $0.account == owner } ?? 0
        return Verdict(
            account: account, release: last, version: releases.filter { $0.account == owner }.count,
            fork: firstOwn == 0 ? nil : releases[firstOwn - 1]
        )
    }

    public func relation(to release: String, of account: String) -> Relation {
        guard releases.contains(where: { $0.id == release }) else { return .unrelated }
        return last.account == account ? .next : .fork
    }

    public func adding(_ release: Release, by account: AccountChain) throws -> SpotProof {
        let others = accounts.filter { $0.id != account.id }
        return try SpotProof(accounts: others + [account], releases: releases + [release])
    }
}
