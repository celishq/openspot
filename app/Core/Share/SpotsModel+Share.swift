import Foundation

extension SpotsModel {
    public func share(_ entry: Entry) {
        Task { await shareSigned(entry) }
    }

    func shareSigned(_ entry: Entry, unlocked: AccountKey? = nil) async {
        let spot = entry.spot
        do {
            var package = try await Self.package(sharing: spot, in: folder).get()
            let owner = await accountRecord()
            var shared: SharedSpot?
            if package.isReleased(built: false), let last = package.releases?.last, let npub = last.npub {
                var page = SharedSpot(
                    file: try await Self.sharedPlace(named: spot.name).get(), symbol: spot.symbol, package: package,
                    signer: await signer(npub: npub, handle: last.handle), isReady: !package.needsCompile
                )
                page.isOwn = last.publicKey == owner?.key.publicKey
                if !page.isReady { await showShared(page) }
                package = try await Self.compiled(package).get()
                if package.isReleased() { return try await send(package, in: page, of: spot) }
                shared = page
            }
            guard let owner else {
                if shared?.isReady == false { closeSheet(moving: true) }
                return await setUpSharing(entry)
            }
            let allowed = unlocked?.publicKey == owner.key.publicKey ? unlocked : nil
            let asked = if let allowed { allowed } else { try await accountKey() }
            guard let key = asked else { return }
            let file = if let shared { shared.file } else { try await Self.sharedPlace(named: spot.name).get() }
            var page = SharedSpot(
                file: file, symbol: spot.symbol, package: package,
                signer: await signer(npub: owner.key.npub, handle: owner.handle), isReady: shared?.isReady ?? !package.needsCompile
            )
            if !page.isReady { shared == nil ? await showShared(page) : await showSharedAgain(page) }
            let released = try await release(package, by: AccountRecord(key: key, handle: owner.handle))
            if let last = released.releases?.last, last.publicKey != key.publicKey, let npub = last.npub {
                page.signer = await signer(npub: npub, handle: last.handle)
                page.isOwn = false
            }
            try await send(released, in: page, of: spot)
        } catch {
            if sharedSpot?.isReady == false { closeSheet(moving: true) }
            toast(.failure("\(spot.name) was not copied. \(Self.reason(error))"))
        }
    }

    private func send(_ package: SpotPackage, in page: SharedSpot, of spot: Spot) async throws {
        var shared = page
        try await Self.zipped(package, to: shared.file).get()
        host.copy(shared.file)
        toast(ToastNote(words: package.notice(name: spot.name)))
        if shared.isReady { return await showShared(shared) }
        shared.isReady = true
        if sharedSpot != nil { await showSharedAgain(shared) }
    }

    private func signer(npub: String, handle: String?) async -> Signer {
        let places = files
        return await Task.detached(priority: .userInitiated) { places.readSigner(npub: npub, handle: handle) }.value
    }

    func showSharedAgain(_ shared: SharedSpot) async {
        sharedSpot = shared
        await reload()
        growingSheet = SharedSpot.id
        sheets[SharedSpot.id]?.show(need: .change)
    }

    private func setUpSharing(_ entry: Entry) async {
        guard let key = try? await Task.detached(priority: .userInitiated, operation: { try AccountKey.make() }).value else { return }
        let id = entry.id
        let folder = files.chop(of: key.npub)
        let chop = await Task.detached(priority: .userInitiated) { folder.read() }.value
        shareSetup = ShareSetup(
            entry: id, account: account, key: key, chop: chop, handle: AccountHandle.suggestion(from: NSFullUserName()),
            resume: { [weak self] key in await self?.resumeSharing(id, unlocked: key) },
            signedHandle: { [files] key in await Task.detached(priority: .userInitiated) { files.readHandle(signedBy: key) }.value }
        )
        await reload()
        open(ShareSetup.id)
    }

    private func resumeSharing(_ id: String, unlocked: AccountKey?) {
        guard let entry = entries.first(where: { $0.id == id }) else { return }
        Task { await shareSigned(entry, unlocked: unlocked) }
    }

    private func showShared(_ shared: SharedSpot) async {
        sharedSpot = shared
        await reload()
        open(SharedSpot.id)
    }

    @concurrent
    private nonisolated static func package(sharing spot: Spot, in folder: SpotsFolder) async -> Result<SpotPackage, Error> {
        Result { try SpotPackage(sharing: spot, from: folder.scan()) }
    }

    @concurrent
    private nonisolated static func compiled(_ package: SpotPackage) async -> Result<SpotPackage, Error> {
        guard package.needsCompile else { return .success(package) }
        do {
            return .success(try await package.compiled())
        } catch {
            return .failure(error)
        }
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

    private var account: Account {
        Account(store: files.account, allows: { [weak self] reason in await self?.allows(reason) ?? false })
    }

    private func accountKey() async throws -> AccountKey? {
        let account = self.account
        return try await Task.detached(priority: .userInitiated, operation: { try await account.signing() }).value
    }

    private func accountRecord() async -> AccountRecord? {
        let store = files.account
        return await Task.detached(priority: .userInitiated) { try? store.record() }.value
    }

    private func release(_ package: SpotPackage, by account: AccountRecord) async throws -> SpotPackage {
        let spots = folder.url
        return try await Task.detached(priority: .userInitiated) { try await package.release(by: account, keepingLogIn: spots) }.value
    }
}
