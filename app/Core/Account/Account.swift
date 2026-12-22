import Foundation

struct Account: Sendable {
    static let refusal = "Only Openspot's own spots can reach your account key."
    static let checkedPlaces = 2
    private static let noWords = "This Mac holds no account words."

    let store: AccountStore
    let allows: @Sendable (String) async -> Bool
    var chains: KnownChains?
    var registries: @Sendable () -> [HandleRegistry] = { [] }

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
            claimed: record?.isClaimed,
            backedUp: record?.isBackedUp,
            sync: record == nil || !store.canSync() ? nil : try store.isSyncing()
        )
    }

    func make(handle: String) async throws {
        _ = try claimed(handle)
        guard try store.key() == nil else { return }
        try await claim(AccountKey.make(), handle: handle)
    }

    func claim(_ key: AccountKey, handle typed: String) async throws {
        let handle = try claimed(typed)
        let kept = try store.record()
        guard kept == nil || kept?.key == key else { return }
        var record = (kept ?? AccountRecord(key: key, since: AccountRecord.day(of: Date()))).named(handle)
        record.isClaimed = try await reserved(record)
        try store.keep(record)
    }

    func claim(quietly: Bool = false) async throws {
        guard var record = try store.record(), !(quietly && record.isClaimed) else { return }
        guard let handle = record.handle.flatMap({ AccountHandle($0) }) else {
            if quietly { return }
            throw SpotError.failed(1, "This account has no handle yet.")
        }
        guard let registry = registry(of: handle) else {
            if quietly { return }
            throw SpotError.failed(1, "\(handle.domain ?? handle.name) is not in your registries. Add it in Settings › Developer.")
        }
        record.isClaimed = try await reserved(record)
        guard record.isClaimed else {
            if quietly { return }
            throw SpotError.failed(1, "\(registry.domain) gave no answer. Check the connection, then try again.")
        }
        try store.keep(record)
    }

    func check(_ typed: String) async -> HandleCheck {
        guard let handle = AccountHandle(typed.lowercased(), domain: registries().first?.domain) else { return .invalid }
        guard let registry = registry(of: handle) else { return .free(handle.text) }
        switch await registry.entry(named: handle.name) {
        case .entry: return .taken(handle.text)
        case .none: return .free(handle.text)
        case .unreachable: return .unknown(handle.text)
        }
    }

    func handle(of phrase: AccountPhrase) async -> String? {
        guard phrase.canSignIn, let id = try? phrase.key().account else { return nil }
        return await handle(ofAccount: id)
    }

    func handle(ofAccount id: String) async -> String? {
        await entry(of: id)?.handle
    }

    private func reserved(_ record: AccountRecord) async throws -> Bool {
        guard let handle = record.handle.flatMap({ AccountHandle($0) }), let registry = registry(of: handle) else { return true }
        do {
            try await registry.reserve(record, chains: chains)
            return true
        } catch is HandleRegistry.NoAnswer {
            return false
        }
    }

    private func registry(of handle: AccountHandle) -> HandleRegistry? {
        handle.domain.flatMap { domain in registries().first { $0.domain == domain } }
    }

    private func claimed(_ typed: String) throws -> String {
        guard let handle = try handleText(typed) else { throw SpotError.failed(1, AccountHandle.rule) }
        return handle
    }

    func words() async throws -> [String] {
        guard let words = try store.key()?.words else { throw SpotError.failed(1, Self.noWords) }
        try await unlock(to: "show your account words", or: "Openspot showed no words")
        return words
    }

    func signing(to act: String = "sign your spot") async throws -> AccountKey? {
        guard let key = try store.key() else { return nil }
        try await unlock(to: act, or: "Openspot signed nothing")
        return key
    }

    func signInKey() throws -> AccountKey? {
        try store.key()
    }

    func signature() throws -> RequestAuthorization? {
        try store.record().map { RequestAuthorization($0, known: chains) }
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
        _ = try handleText(handle)
        let first = try phrase.key()
        try await unlock(to: act, or: "Openspot didn't sign in")
        guard let words = first.words, let id = first.account else { throw SpotError.failed(1, "Type all 12 words first.") }
        let found = await entry(of: id)
        let chains = known + (found?.chain.map { [$0] } ?? []) + (self.chains?.every(of: id) ?? [])
        let chain = chains.filter { $0.id == id }.max { $0.keys.count < $1.keys.count }
        if let chain { _ = try? self.chains?.newest(chain) }
        let key = try AccountKey(words: words, index: (chain?.keys.count ?? 1) - 1)
        let name = try handleText(handle) ?? found?.handle ?? signed
        try store.keep(AccountRecord(key: key, isBackedUp: true, isClaimed: name == nil || name == found?.handle, handle: name, history: chain?.events ?? []))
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
        try store.keep(AccountRecord(key: next, isBackedUp: record.isBackedUp, handle: record.handle, since: record.since, history: chain.events))
        return vouched.count
    }

    func name(_ typed: String) async throws {
        guard let record = try store.record() else { return }
        var named = record.named(try claimed(typed))
        named.isClaimed = try await reserved(named)
        try store.keep(named)
    }

    func signOut() async throws {
        try await unlock(to: "sign out of your account", or: "your account stays")
        try store.remove()
    }

    func sync(_ isOn: Bool) async throws {
        try await unlock(to: "change where your account is kept", or: "your account stays where it is")
        try store.setSyncing(isOn)
    }

    private func handleText(_ typed: String?) throws -> String? {
        guard let typed, !typed.isEmpty else { return nil }
        guard let handle = AccountHandle(typed, domain: registries().first?.domain) else { throw SpotError.failed(1, AccountHandle.rule) }
        return handle.text
    }

    private func entry(of id: String) async -> (handle: String, chain: AccountChain?)? {
        for registry in registries() {
            if case .entry(let handle, let chain) = await registry.entry(ofAccount: id), chain == nil || chain?.id == id { return (handle, chain) }
        }
        return nil
    }

    func unlock(to act: String, or outcome: String) async throws {
        guard await allows(act) else { throw SpotError.failed(1, "Touch ID didn't pass, so \(outcome).") }
    }
}
