import Foundation

struct Account: Sendable {
    static let refusal = "Only Openspot's own spots can reach your account key."
    static let checkedPlaces = 2
    private static let noWords = "This Mac holds no account words."

    let store: AccountStore
    let allows: @Sendable (String) async -> Bool
    var chains: KnownChains?
    var handles: HandleIndex?

    func admit(_ caller: Spot?) throws {
        guard caller?.reachesAccountKey == true else { throw SpotError.failed(1, Self.refusal) }
    }

    func status() throws -> AccountStatus {
        let record = try store.record()
        return AccountStatus(
            signedIn: record != nil,
            id: record?.account,
            npub: record?.key.npub,
            handle: record?.handle,
            since: record?.since,
            backedUp: record?.isBackedUp,
            sync: record == nil || !store.canSync() ? nil : try store.isSyncing()
        )
    }

    func make(handle: String?) async throws {
        if let handle, AccountHandle(handle) == nil { throw SpotError.failed(1, AccountHandle.rule) }
        guard try store.key() == nil else { return }
        try await keep(AccountKey.make(), handle: handle)
    }

    func keep(_ key: AccountKey, handle: String?) async throws {
        guard try store.key() == nil else { return }
        try store.keep(try await claimed(AccountRecord(key: key, handle: handle, since: AccountRecord.day(of: Date()))))
    }

    func handle(of phrase: AccountPhrase) async -> String? {
        guard phrase.canSignIn, let handles, let id = try? phrase.key().account else { return nil }
        return await handles.handle(of: id)
    }

    func claimAgain() async throws {
        guard let handles, let record = try store.record(), record.isUnclaimed else { return }
        guard try await handles.claim(record, chains: chains), try store.record() == record else { return }
        try store.keep(record.claimed(true))
    }

    func words() async throws -> [String] {
        guard let words = try store.key()?.words else { throw SpotError.failed(1, Self.noWords) }
        try await unlock(to: "show your account words", or: "Openspot showed no words")
        return words
    }

    func signing() async throws -> AccountKey? {
        guard let key = try store.key() else { return nil }
        try await unlock(to: "sign your spot", or: "Openspot signed nothing")
        return key
    }

    func choices(at places: [Int]) throws -> [[String]] {
        guard let key = try store.key(), key.words != nil else { throw SpotError.failed(1, Self.noWords) }
        return places.map { key.choices(at: $0) }
    }

    func confirm(_ picks: [(place: Int, word: String)]) async throws {
        guard let words = try store.key()?.words else { throw SpotError.failed(1, Self.noWords) }
        try await unlock(to: "check your account words", or: "Openspot checked no words")
        let isRight = picks.allSatisfy { words.indices.contains($0.place - 1) && $0.word.lowercased() == words[$0.place - 1] }
        guard isRight, Set(picks.map(\.place)).count >= Self.checkedPlaces else {
            throw SpotError.failed(1, "One of these words is wrong. Look at your words again.")
        }
        try store.markBackedUp()
    }

    @discardableResult
    func signIn(_ phrase: AccountPhrase, handle: String? = nil, known: [AccountChain] = [], to act: String = "sign in to your account") async throws -> AccountKey {
        guard phrase.canSignIn else { throw SpotError.failed(1, phrase.problem ?? "Type all 12 words first.") }
        if let handle, AccountHandle(handle) == nil { throw SpotError.failed(1, AccountHandle.rule) }
        let first = try phrase.key()
        let id = first.account
        let indexed = if let id, let handles { await handles.lookup(id) } else { nil as (handle: String?, chain: AccountChain?)? }
        let chain = indexed?.chain
        let newest = (known + (chain.map { [$0] } ?? [])).filter { $0.id == id }.map { $0.keys.count - 1 }.max() ?? 0
        let key = try first.words.map { try AccountKey(words: $0, index: newest) } ?? first
        try await unlock(to: act, or: "Openspot didn't sign in")
        if let chain { _ = try? chains?.newest(chain) }
        let record = AccountRecord(key: key, isBackedUp: true, handle: handle)
        try store.keep(handle != nil && handle == indexed?.handle ? record : try await claimed(record))
        return key
    }

    @discardableResult
    func replaceKey(_ phrase: AccountPhrase) async throws -> Int {
        guard let record = try store.record(), let words = record.key.words else { throw SpotError.failed(1, Self.noWords) }
        guard phrase.canSignIn, (try? phrase.key().words) == words else { throw SpotError.failed(1, "These are not the words of your account.") }
        let next = try AccountKey(words: words, index: record.key.index + 1)
        let vouched = record.account.map { chains?.lastReleases(of: $0) ?? [] } ?? []
        let chain = try record.chain(known: chains).rotated(to: next, vouching: vouched)
        try await unlock(to: "replace your key", or: "your key stays")
        try chains?.keep(chain)
        try store.keep(AccountRecord(key: next, isBackedUp: record.isBackedUp, handle: record.handle, isUnclaimed: true, since: record.since))
        return vouched.count
    }

    func name(_ handle: String) async throws {
        guard AccountHandle(handle) != nil else { throw SpotError.failed(1, AccountHandle.rule) }
        guard let record = try store.record() else { return }
        try store.keep(try await claimed(record.named(handle), unlessIndexed: true))
    }

    func signOut() async throws {
        try await unlock(to: "sign out of your account", or: "your account stays")
        try store.remove()
    }

    func sync(_ isOn: Bool) async throws {
        try await unlock(to: "change where your account is kept", or: "your account stays where it is")
        try store.setSyncing(isOn)
    }

    private func claimed(_ record: AccountRecord, unlessIndexed: Bool = false) async throws -> AccountRecord {
        guard let handles, let handle = record.handle else { return record }
        if unlessIndexed, let id = record.account, await handles.handle(of: id) == handle { return record.claimed(true) }
        return record.claimed(try await handles.claim(record, chains: chains))
    }

    private func unlock(to act: String, or outcome: String) async throws {
        guard await allows(act) else { throw SpotError.failed(1, "Touch ID didn't pass, so \(outcome).") }
    }
}
