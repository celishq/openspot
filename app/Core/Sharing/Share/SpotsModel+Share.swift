import Foundation

extension SpotsModel {
    public func claimHandle() async {
        let account = account
        await Task.detached(priority: .utility) { try? await account.claim(quietly: true) }.value
    }

    public func share(_ entry: Entry) {
        startSharing(entry, unlocked: nil)
    }

    private func startSharing(_ entry: Entry, unlocked: AccountKey?) {
        guard sharing.insert(entry.id).inserted else { return }
        Task {
            await shareSigned(entry, unlocked: unlocked)
            sharing.remove(entry.id)
        }
    }

    func shareSigned(_ entry: Entry, unlocked: AccountKey? = nil) async {
        let spot = entry.spot
        do {
            let owner = await accountRecord()
            let file = try await Self.sharedPlace(named: spot.name).get()
            var page: SharedSpot?
            if let account = owner?.account, openSheetID != AccountSheet.id {
                page = SharedSpot(file: file, symbol: spot.symbol, author: await author(account: account, handle: owner?.handle, owner: owner))
                if let page { await showShared(page) }
            }
            let release = try await NextRelease(spot, in: folder, owner: owner?.account, places: files)
            if let base = release.unchanged {
                let unchanged = SharedSpot(file: file, symbol: spot.symbol, author: await author(account: base.last.account, handle: base.last.handle, owner: owner))
                if unchanged != page { await showShared(unchanged) }
                page = unchanged
            }
            let shown = page
            let id = entry.id
            let symbol = spot.symbol
            guard case let (package, proof)? = try await release.signed(by: { try await self.signer(of: id, symbol: symbol, owner: owner, unlocked: unlocked, file: file, page: shown) }) else { return }
            let signed = SharedSpot(file: file, symbol: spot.symbol, author: await author(account: proof.last.account, handle: proof.last.handle, owner: owner))
            try await send(package, in: signed, of: spot)
        } catch {
            if sharedSpot?.isReady == false { closeSheet(moving: true) }
            toast(.failure("\(spot.name) was not copied. \(SpotError.reason(of: error))"))
        }
    }

    private func signer(of id: String, symbol: String, owner: AccountRecord?, unlocked: AccountKey?, file: URL, page: SharedSpot?) async throws -> NextRelease.Signer? {
        guard let owner else {
            if page != nil { closeSheet(moving: true) }
            await setUpSharing(id)
            return nil
        }
        let allowed = unlocked?.publicKey == owner.key.publicKey ? unlocked : nil
        let asked = if let allowed { allowed } else { try await accountKey() }
        guard let key = asked else {
            if page != nil { closeSheet(moving: true) }
            return nil
        }
        let chain = try owner.chain(known: files.knownChains)
        let signing = SharedSpot(file: file, symbol: symbol, author: await author(account: chain.id, handle: owner.handle, owner: owner))
        if signing != page { await showShared(signing) }
        return (owner, key)
    }

    private func send(_ package: SpotPackage, in page: SharedSpot, of spot: Spot) async throws {
        var shared = page
        try await Self.zipped(package, to: shared.file).get()
        host.copy(shared.file)
        toast(ToastNote(words: package.notice(name: spot.name)))
        shared.isReady = true
        shared.fileCount = package.files.count
        shared.package = package
        shared.publication = Publication(places: files, account: account)
        if sharedSpot != nil { await showSharedAgain(shared) }
    }

    private func author(account: String, handle: String?, owner: AccountRecord?) async -> Author {
        let places = files
        let status = owner.map(AccountStatus.init)
        return await Task.detached(priority: .userInitiated) { places.readAuthor(account: account, handle: handle).known(to: status) }.value
    }

    func showSharedAgain(_ shared: SharedSpot) async {
        sharedSpot = shared
        await reload()
        growingSheet = SharedSpot.id
        runsByID[SharedSpot.id]?.show(need: .change)
    }

    private func setUpSharing(_ id: String) async {
        guard let key = try? await Task.detached(priority: .userInitiated, operation: { try AccountKey.make() }).value else { return }
        let folder = files.chop(of: key.account ?? "")
        let chop = await Task.detached(priority: .userInitiated) { folder.read() }.value
        let draft = AccountDraft(account: account, suggestion: AccountHandle.suggestion(from: NSFullUserName()), key: key)
        accountSheet = AccountSheet(
            entry: id, account: account, draft: draft, key: key, chop: chop, handle: draft.handle,
            resume: { [weak self] key in await self?.resumeSharing(id, unlocked: key) },
            signedHandle: { [files, account] key in
                guard let id = key.account else { return nil }
                if let found = await account.handle(ofAccount: id) { return found }
                return await Task.detached(priority: .userInitiated) { files.readHandle(of: id) }.value
            }
        )
        await reload()
        open(AccountSheet.id)
    }

    private func resumeSharing(_ id: String, unlocked: AccountKey?) {
        guard let entry = entries.first(where: { $0.id == id }) else { return }
        startSharing(entry, unlocked: unlocked)
    }

    private func showShared(_ shared: SharedSpot) async {
        let places = files
        Task.detached(priority: .utility) { await places.refreshHandle(of: shared.author.account, handle: shared.author.handle) }
        sharedSpot = shared
        await reload()
        runsByID[SharedSpot.id]?.show(need: .change)
        if openSheetID != SharedSpot.id { open(SharedSpot.id) }
        await runs.opening.waitForStart(of: SharedSpot.id)
    }

    @concurrent
    private nonisolated static func sharedPlace(named name: String) async -> Result<URL, Error> {
        Result {
            let place = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-shared/\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            return place.appendingPathComponent(SpotPackage.fileName(for: name))
        }
    }

    @concurrent
    private nonisolated static func zipped(_ package: SpotPackage, to file: URL) async -> Result<Void, Error> {
        Result { try package.zip(to: file) }
    }

    var account: Account {
        Account(store: files.account, allows: { [weak self] reason in await self?.allows(reason) ?? false }, chains: files.knownChains, registries: { [files] in files.readRegistries() })
    }

    private func accountKey() async throws -> AccountKey? {
        let account = self.account
        return try await Task.detached(priority: .userInitiated, operation: { try await account.signing() }).value
    }

    private func accountRecord() async -> AccountRecord? {
        let store = files.account
        return await Task.detached(priority: .userInitiated) { try? store.record() }.value
    }
}
