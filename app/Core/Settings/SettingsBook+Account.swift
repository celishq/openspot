import Foundation

extension SettingsBook {
    private var keyAccount: Account? {
        guard let model else { return nil }
        return Account(store: model.files.account, allows: { [weak model] reason in await model?.allows(reason) ?? false }, chains: model.files.knownChains, registries: { [files = model.files] in files.readRegistries() })
    }

    @discardableResult
    public func makeAccount(handle: String, key: AccountKey? = nil) async -> String? {
        await failure { account in
            if let key { try await account.claim(key, handle: handle) } else { try await account.make(handle: handle) }
        }
    }

    public func readHandleDomain() -> String? {
        model?.files.readRegistries().first?.domain
    }

    public func check(handle: String) async -> HandleCheck {
        await keyAccount?.check(handle) ?? .invalid
    }

    public func signOut() async {
        await act { try await $0.signOut() }
    }

    public func sync(_ isOn: Bool) async {
        await act { try await $0.sync(isOn) }
    }

    public func keep(secret value: String, of row: SettingRow) async {
        guard let model else { return }
        if let failure = await model.keep(secret: value, key: row.key, of: row.spot) {
            say(failure)
        } else {
            await read()
        }
    }

    public func words() async -> (words: [String], failure: String?) {
        guard let keyAccount else { return ([], nil) }
        do {
            return (try await keyAccount.words(), nil)
        } catch {
            return ([], Self.reason(error))
        }
    }

    public func copy(words: [String]) {
        guard let model, let board = model.runs.api?.mac.clipboard else { return }
        do {
            copiedWords = try Clipboard(board: board).copy(secret: words.joined(separator: " "), clock: model.runs.clock)
            say("Copied your words. Openspot clears them from the clipboard in 1 minute.")
        } catch {
            model.toast(.failure(Self.reason(error)))
        }
    }

    func forgetCopiedWords() {
        if let loan = copiedWords { _ = model?.runs.api?.mac.clipboard?.end(loan) }
        copiedWords = nil
    }

    public func choices(at places: [Int]) -> [[String]] {
        (try? keyAccount?.choices(at: places)) ?? []
    }

    public func confirm(_ places: [Int], _ picked: [String]) async -> String? {
        await failure { try await $0.confirm(Array(zip(places, picked)).map { (place: $0.0, word: $0.1) }) }
    }

    public func signIn(_ phrase: String, handle: String = "") async -> String? {
        let typed = AccountPhrase(phrase)
        let signed = handle.isEmpty ? (try? typed.key()).flatMap { readHandle(signedBy: $0) } : nil
        return await failure { try await $0.signIn(typed, handle: handle.isEmpty ? nil : handle, signed: signed) }
    }

    public func replaceKey(_ phrase: String) async -> String? {
        var vouched = 0
        let failure = await failure { vouched = try await $0.replaceKey(AccountPhrase(phrase)) }
        guard failure == nil else { return failure }
        say(Self.replacedLine(vouched: vouched))
        return nil
    }

    static func replacedLine(vouched: Int) -> String {
        let spots = vouched == 1 ? "1 spot" : "\(vouched) spots"
        return "Replaced your key. It vouches for \(spots) you signed. A spot that this Mac doesn't know needs one new share."
    }

    public func name(account handle: String) async -> String? {
        await failure { try $0.name(handle) }
    }

    public func handle(of phrase: String) async -> String? {
        let typed = AccountPhrase(phrase)
        guard let keyAccount, let key = try? typed.key() else { return nil }
        return await keyAccount.handle(of: typed) ?? readHandle(signedBy: key)
    }

    public func reserve() async {
        let handle = account?.handle ?? ""
        say(await failure { try await $0.reserve() } ?? "Claimed \(handle).")
    }

    public func readSignedHandle() -> String? {
        guard let key = try? model?.files.account.key() else { return nil }
        return readHandle(signedBy: key)
    }

    private func readHandle(signedBy key: AccountKey) -> String? {
        key.account.flatMap { model?.files.readHandle(of: $0) }
    }

    public func line(of phrase: String) -> [String: String] {
        AccountPhrase(phrase).line(isSignedIn: account?.signedIn == true)
    }

    private func act(_ work: (Account) async throws -> Void) async {
        if let failure = await failure(work) { model?.toast(.failure(failure)) }
    }

    private func failure(_ work: (Account) async throws -> Void) async -> String? {
        guard let keyAccount else { return nil }
        let failure: String?
        do {
            try await work(keyAccount)
            failure = nil
        } catch {
            failure = Self.reason(error)
        }
        await read()
        return failure
    }

    private static func reason(_ error: Error) -> String {
        (error as? SpotError)?.reason ?? error.localizedDescription
    }
}
