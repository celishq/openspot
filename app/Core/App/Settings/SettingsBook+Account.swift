import Foundation

extension SettingsBook {
    private var keyAccount: Account? {
        guard let model else { return nil }
        return Account(store: model.files.account, allows: { [weak model] reason in await model?.allows(reason) ?? false }, chains: model.files.knownChains, registries: { [files = model.files] in files.readRegistries() })
    }

    @discardableResult
    public func makeAccount(handle: String) async -> String? {
        await failure { try await $0.make(handle: handle) }
    }

    public func draft() -> AccountDraft? {
        keyAccount.map { AccountDraft(account: $0, suggestion: AccountHandle.suggestion(from: NSFullUserName())) }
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

    public func reveal(secret row: SettingRow) async {
        guard let model, await model.allows("show the \(row.title) of \(row.name)"),
              let value = model.files.secrets.values(of: row.spot)[row.key], shown[row.item] != value else { return }
        shown[row.item] = value
    }

    public func hide(secret row: SettingRow) {
        if shown[row.item] != nil { shown[row.item] = nil }
    }

    func hideChangedSecrets() {
        guard !shown.isEmpty, let secrets = model?.files.secrets else { return }
        let still = shown.filter { item, value in rows.row(item).map { secrets.values(of: $0.spot)[$0.key] == value } ?? false }
        if still != shown { shown = still }
    }

    public func copy(secret text: String, of row: SettingRow) {
        lend(text, saying: "Copied the \(row.title). Openspot clears it from the clipboard in 1 minute.")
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
        lend(words.joined(separator: " "), saying: "Copied your words. Openspot clears them from the clipboard in 1 minute.")
    }

    private func lend(_ secret: String, saying words: String) {
        guard let model, let board = model.runs.api?.mac.clipboard else { return }
        do {
            copiedSecret = try Clipboard(board: board).copy(secret: secret, clock: model.runs.clock)
            say(words)
        } catch {
            model.toast(.failure(Self.reason(error)))
        }
    }

    func forgetCopiedSecret() {
        if let loan = copiedSecret { _ = model?.runs.api?.mac.clipboard?.end(loan) }
        copiedSecret = nil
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
        await failure { try await $0.name(handle) }
    }

    public func handle(of phrase: String) async -> String? {
        let typed = AccountPhrase(phrase)
        guard let keyAccount, let key = try? typed.key() else { return nil }
        return await keyAccount.handle(of: typed) ?? readHandle(signedBy: key)
    }

    public func claim() async {
        let handle = account?.handle ?? ""
        say(await failure { try await $0.claim() } ?? "Claimed \(handle).")
    }

    public func readSignedHandle() -> String? {
        guard let key = try? model?.files.account.key() else { return nil }
        return readHandle(signedBy: key)
    }

    private func readHandle(signedBy key: AccountKey) -> String? {
        key.account.flatMap { model?.files.readHandle(of: $0) }
    }

    public func remark(of phrase: String) -> Remark? {
        AccountPhrase(phrase).remark(isSignedIn: account?.signedIn == true)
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
