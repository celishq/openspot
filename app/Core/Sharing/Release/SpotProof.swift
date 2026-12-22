import Foundation

public struct SpotProof: Equatable, Sendable {
    public enum Relation: Sendable {
        case next, fork, unrelated
    }

    public static let folder = ".openspot"
    public static let fileName = "proof.jsonl"
    public static let blobsName = "blobs"

    public let accounts: [AccountChain]
    public let releases: [Release]
    public let owner: AccountChain
    public let named: [String]
    let owners: [String]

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
            guard release.version == index + 1 else {
                throw SpotError.fault("A release gives a version that does not match the releases before it.")
            }
            if place < account.keys.count - 1, !releases[index...].contains(where: { later in
                later.account == release.account && ((account.place(of: later.event.publicKey) ?? 0) > place || account.vouches(later.id, over: place))
            }) {
                throw SpotError.fault("A release is signed by a key that its account replaced, and nothing that the account signed later vouches for it.")
            }
        }
        var owners = [first.account]
        var named = first.authors
        for release in releases.dropFirst() {
            if let owner = owners.last, release.account != owner, named.contains(release.account) {
                owners.append(owner)
            } else {
                owners.append(release.account)
                named = release.authors
            }
        }
        guard let owner = accounts.first(where: { $0.id == owners.last }) else {
            throw SpotError.fault("The proof holds no account that owns the spot.")
        }
        self.accounts = accounts
        self.releases = releases
        self.owner = owner
        self.owners = owners
        self.named = named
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

    func write(beside spot: URL) throws {
        let place = spot.appendingPathComponent(Self.folder, isDirectory: true)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: place.appendingPathComponent(Self.fileName), options: .atomic)
    }

    func signs(_ files: SpotDigest) -> Bool {
        SpotDigest(Array(last.files)).written == files.written
    }

    func holds(_ release: String) -> Bool {
        releases.contains { $0.id == release }
    }

    func follows(_ own: SpotProof) -> Bool {
        guard let index = releases.firstIndex(where: { $0.id == own.last.id }) else { return false }
        return owners[index...].allSatisfy { $0 == own.owner.id }
    }

    public var hashes: Set<String> {
        Set(releases.flatMap { $0.files.map(\.hash) } + releases.compactMap(\.chop))
    }

    public var text: String {
        (accounts.flatMap(\.events) + releases.map(\.event)).map { $0.line + "\n" }.joined()
    }

    public var last: Release {
        releases[releases.count - 1]
    }

    public var version: Int {
        last.version
    }

    public var fork: Release? {
        firstOwned == 0 ? nil : releases[firstOwned - 1]
    }

    var firstOwned: Int {
        owners.firstIndex(of: owner.id) ?? 0
    }

    func accepts(_ account: String?) -> Bool {
        account.map { $0 == owner.id || named.contains($0) } ?? false
    }

    public var author: Author {
        Author(account: owner.id, handle: releases.last { $0.account == owner.id }?.handle, chop: .plain)
    }

    public var signer: Author {
        Author(account: last.account, handle: last.handle, chop: .plain)
    }

    public func authors(chop: (String) -> Chop = { _ in .plain }) -> [Author] {
        var order = [owner.id]
        for release in releases where !order.contains(release.account) { order.append(release.account) }
        return order.map { account in
            let own = releases.filter { $0.account == account }
            return Author(
                account: account, handle: own.last?.handle, chop: chop(account), versions: own.map(\.version), isForkSource: fork?.account == account,
                shortKey: accounts.first { $0.id == account }.map { AccountKey.short(AccountKey.npub(of: $0.current)) }
            )
        }
    }

    public func chop(of account: String) -> String? {
        releases.last { $0.account == account && $0.chop != nil }?.chop
    }

    public var lines: [String] {
        let day = Date(timeIntervalSince1970: TimeInterval(last.event.createdAt)).formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let forked = fork.map { ["Forked from \(Author(account: $0.account, handle: $0.handle, chop: .plain).name) Version \($0.version)"] } ?? []
        let owned = last.account == owner.id ? [] : ["Owned by \(author.name), account \(owner.id)"]
        return ["Signed by \(signer.name), account \(last.account)", "Version \(version) of \(last.spot), \(day)"] + owned + forked
    }

    public func check(_ files: [Release.File]) throws {
        let named = last.files
        let found = Set(files)
        if let missing = named.subtracting(found).map(\.path).sorted().first, !found.contains(where: { $0.path == missing }) {
            throw SpotError.fault("\(missing) is missing, so this is not the spot that was signed.")
        }
        if let changed = found.subtracting(named).map(\.path).sorted().first {
            let word = named.contains(where: { $0.path == changed }) ? "changed" : "was added"
            throw SpotError.fault("\(changed) \(word) after the spot was signed.")
        }
    }

    public func relation(to release: String, of account: String) -> Relation {
        guard releases.contains(where: { $0.id == release }) else { return .unrelated }
        return owner.id == account ? .next : .fork
    }

    public func isUpdate(of release: String, by account: String) -> Bool {
        relation(to: release, of: account) == .next && last.id != release
    }

    public func checked(by chains: KnownChains) throws -> SpotProof {
        try SpotProof(accounts: accounts.map(chains.newest), releases: releases)
    }

    public func adding(_ release: Release, by account: AccountChain) throws -> SpotProof {
        let others = accounts.filter { $0.id != account.id }
        return try SpotProof(accounts: others + [account], releases: releases + [release])
    }
}
