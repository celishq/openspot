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
        let place = spot.url.deletingLastPathComponent()
        do {
            let owner = await accountRecord()
            let file = try await Self.sharedPlace(named: spot.name).get()
            var page: SharedSpot?
            if let account = owner?.account, openSheetID != ShareSetup.id {
                page = SharedSpot(file: file, symbol: spot.symbol, author: await author(account: account, handle: owner?.handle))
                if let page { await showShared(page) }
            }
            let proofs = files.proofs
            let (id, read, base) = try await Self.sharing(spot, in: folder, owner: owner?.account, proofs: proofs).get()
            var package = read
            let blob: @Sendable (String) -> Data? = { proofs.readBlob($0) ?? (try? Data(contentsOf: place.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName).appendingPathComponent($0))) }
            if let base, SpotDigest(Array(base.last.files)).written == SpotDigest(package.releaseFiles).written {
                let unchanged = SharedSpot(file: file, symbol: spot.symbol, author: await author(account: base.last.account, handle: base.last.handle))
                if unchanged != page { await showShared(unchanged) }
                page = unchanged
                package = try await Self.compiled(package).get()
                if (try? base.check(package.releaseFiles)) != nil { return try await send(package.proving(base, blob: blob), in: unchanged, of: spot) }
            }
            guard let owner else {
                if page != nil { closeSheet(moving: true) }
                return await setUpSharing(entry)
            }
            let allowed = unlocked?.publicKey == owner.key.publicKey ? unlocked : nil
            let asked = if let allowed { allowed } else { try await accountKey() }
            guard let key = asked else {
                if page != nil { closeSheet(moving: true) }
                return
            }
            let chain = try owner.chain(known: files.knownChains)
            let signing = SharedSpot(file: file, symbol: spot.symbol, author: await author(account: chain.id, handle: owner.handle))
            if signing != page { await showShared(signing) }
            package = try await Self.compiled(package).get()
            let chop = await Self.readChop(files.chop(of: chain.id))
            let proof = try package.signed(spot: id, over: base, by: chain, key: key, handle: owner.handle, chop: chop?.hash)
            try await Self.keep(proof, blobs: package.files.filter { !SpotDigest.isBuilt($0.path) }.map(\.contents) + (chop?.blobs ?? []), in: proofs).get()
            try await send(package.proving(proof, blob: blob), in: signing, of: spot)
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
        shared.isReady = true
        shared.fileCount = package.files.count
        if sharedSpot != nil { await showSharedAgain(shared) }
    }

    private func author(account: String, handle: String?) async -> Author {
        let places = files
        return await Task.detached(priority: .userInitiated) { places.readAuthor(account: account, handle: handle) }.value
    }

    func showSharedAgain(_ shared: SharedSpot) async {
        sharedSpot = shared
        await reload()
        growingSheet = SharedSpot.id
        runsByID[SharedSpot.id]?.show(need: .change)
    }

    private func setUpSharing(_ entry: Entry) async {
        guard let key = try? await Task.detached(priority: .userInitiated, operation: { try AccountKey.make() }).value else { return }
        let id = entry.id
        let folder = files.chop(of: key.account ?? "")
        let chop = await Task.detached(priority: .userInitiated) { folder.read() }.value
        let draft = AccountDraft(account: account, suggestion: AccountHandle.suggestion(from: NSFullUserName()), key: key)
        shareSetup = ShareSetup(
            entry: id, account: account, draft: draft, key: key, chop: chop, handle: draft.handle,
            resume: { [weak self] key in await self?.resumeSharing(id, unlocked: key) },
            signedHandle: { [files, account] key in
                guard let id = key.account else { return nil }
                if let found = await account.handle(ofAccount: id) { return found }
                return await Task.detached(priority: .userInitiated) { files.readHandle(of: id) }.value
            }
        )
        await reload()
        open(ShareSetup.id)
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
    }

    @concurrent
    private nonisolated static func sharing(_ spot: Spot, in folder: SpotsFolder, owner: String?, proofs: Proofs) async -> Result<(String, SpotPackage, SpotProof?), Error> {
        do {
            return .success(try await Publication.read(spot, in: folder, owner: owner, proofs: proofs))
        } catch {
            return .failure(error)
        }
    }

    @concurrent
    private nonisolated static func keep(_ proof: SpotProof, blobs: [Data], in proofs: Proofs) async -> Result<Void, Error> {
        Result {
            try proofs.keep(proof)
            try proofs.keepBlobs(blobs)
        }
    }

    @concurrent
    private nonisolated static func readChop(_ folder: ChopFolder) async -> (files: ChopFiles, hash: String, blobs: [Data])? {
        ChopFiles.read(folder)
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
