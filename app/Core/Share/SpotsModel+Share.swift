import Foundation

extension SpotsModel {
    public func share(_ entry: Entry) {
        Task { await shareSigned(entry) }
    }

    func shareSigned(_ entry: Entry) async {
        let spot = entry.spot
        guard let owner = await accountRecord() else { return await setUpSharing(entry) }
        do {
            let package = try await Self.package(sharing: spot, in: folder).get()
            guard let key = try await accountKey() else { return }
            let file = try await Self.sharedPlace(named: spot.name).get()
            let places = files
            let signer = await Task.detached(priority: .userInitiated) { places.readSigner(npub: owner.key.npub, handle: owner.handle) }.value
            var shared = SharedSpot(file: file, symbol: spot.symbol, package: package, signer: signer, isReady: !package.needsCompile)
            if !shared.isReady { await showShared(shared) }
            let released = try await release(package, by: AccountRecord(key: key, handle: owner.handle))
            try await Self.zipped(released, to: file).get()
            if let last = released.releases?.last, last.publicKey != key.publicKey, let npub = last.npub {
                shared.signer = await Task.detached(priority: .userInitiated) { places.readSigner(npub: npub, handle: last.handle) }.value
                shared.isOwn = false
            }
            host.copy(file)
            toast(ToastNote(words: released.notice(name: spot.name)))
            if shared.isReady { return await showShared(shared) }
            shared.isReady = true
            if sharedSpot != nil { await showSharedAgain(shared) }
        } catch {
            if sharedSpot?.isReady == false { closeSheet(moving: true) }
            toast(.failure("\(spot.name) was not copied. \(Self.reason(error))"))
        }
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
            resume: { [weak self] in await self?.resumeSharing(id) },
            ownKey: { [weak self] in await self?.openSettings(at: .account) }
        )
        await reload()
        open(ShareSetup.id)
    }

    private func resumeSharing(_ id: String) {
        guard let entry = entries.first(where: { $0.id == id }) else { return }
        Task { await shareSigned(entry) }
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
