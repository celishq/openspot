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
            isUnclaimed: record?.isUnclaimed == true ? true : nil,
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
        let kept = try store.record()
        guard kept == nil || kept?.key == key else { return }
        let record = kept ?? AccountRecord(key: key, since: AccountRecord.day(of: Date()))
        try store.keep(record)
        try await take(handle, over: record)
    }

    func handle(of phrase: AccountPhrase) async -> String? {
        guard phrase.canSignIn, let handles, let id = try? phrase.key().account else { return nil }
        return await handles.handle(of: id)
    }

    func refresh() async throws {
        guard let handles, var record = try store.record(), let id = record.account else { return }
        if let words = record.key.words, let chain = await handles.lookup(id)?.chain, chain.keys.count - 1 > record.key.index,
           let current = try? record.chain(known: chains), chain.holds(current) {
            _ = try? chains?.newest(chain)
            record = AccountRecord(
                key: try AccountKey(words: words, index: chain.keys.count - 1), isBackedUp: record.isBackedUp, handle: record.handle,
                isUnclaimed: record.isUnclaimed, since: record.since, history: chain.events
            )
            try store.keep(record)
        }
        try await claim(record)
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
    func signIn(_ phrase: AccountPhrase, handle: String? = nil, signed: String? = nil, known: [AccountChain] = [], to act: String = "sign in to your account") async throws -> AccountKey {
        guard phrase.canSignIn else { throw SpotError.failed(1, phrase.problem ?? "Type all 12 words first.") }
        if let handle, AccountHandle(handle) == nil { throw SpotError.failed(1, AccountHandle.rule) }
        let first = try phrase.key()
        try await unlock(to: act, or: "Openspot didn't sign in")
        guard let words = first.words, let id = first.account else {
            try store.keep(AccountRecord(key: first, isBackedUp: true))
            return first
        }
        let indexed = await handles?.lookup(id)
        let found = known + (indexed?.chain.map { [$0] } ?? []) + (chains?.every(of: id) ?? [])
        let chain = found.filter { $0.id == id }.max { $0.keys.count < $1.keys.count }
        if let chain { _ = try? chains?.newest(chain) }
        let key = try AccountKey(words: words, index: (chain?.keys.count ?? 1) - 1)
        let name = handle ?? indexed?.handle ?? signed
        let record = AccountRecord(key: key, isBackedUp: true, handle: name, history: chain?.events ?? [])
        guard let handles, let name, name != indexed?.handle else {
            try store.keep(record)
            return key
        }
        try store.keep(record.claimed(try await handles.claim(record, chains: chains)))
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
        try store.keep(AccountRecord(key: next, isBackedUp: record.isBackedUp, handle: record.handle, isUnclaimed: true, since: record.since, history: chain.events))
        return vouched.count
    }

    func name(_ handle: String) async throws {
        guard AccountHandle(handle) != nil else { throw SpotError.failed(1, AccountHandle.rule) }
        guard let record = try store.record() else { return }
        if let id = record.account, record.handle != handle, await handles?.handle(of: id) == handle {
            return try store.keep(record.named(handle).claimed(true))
        }
        try await take(handle, over: record)
    }

    func signOut() async throws {
        try await unlock(to: "sign out of your account", or: "your account stays")
        try store.remove()
    }

    func sync(_ isOn: Bool) async throws {
        try await unlock(to: "change where your account is kept", or: "your account stays where it is")
        try store.setSyncing(isOn)
    }

    private func take(_ handle: String?, over record: AccountRecord) async throws {
        guard handle != record.handle || record.isUnclaimed else { return }
        let named = record.named(handle).claimed(false)
        try store.keep(named)
        try await claim(named)
    }

    private func claim(_ record: AccountRecord) async throws {
        guard let handles, record.isUnclaimed else { return }
        let isKept: Bool
        do {
            isKept = try await handles.claim(record, chains: chains)
        } catch {
            let indexed = if let id = record.account { await handles.handle(of: id) } else { nil as String? }
            if let current = try store.record(), current.handle == record.handle { try store.keep(current.named(indexed).claimed(true)) }
            throw error
        }
        guard isKept, let current = try store.record(), current.key == record.key else { return }
        guard current.handle == record.handle else {
            let again = current.claimed(false)
            try store.keep(again)
            return try await claim(again)
        }
        try store.keep(current.claimed(true))
    }

    private func unlock(to act: String, or outcome: String) async throws {
        guard await allows(act) else { throw SpotError.failed(1, "Touch ID didn't pass, so \(outcome).") }
    }
}
