import Foundation

extension SpotsModel {
    public func share(_ entry: Entry) {
        Task { await shareSigned(entry) }
    }

    func shareSigned(_ entry: Entry, unlocked: AccountKey? = nil) async {
        let spot = entry.spot
        let place = spot.url.deletingLastPathComponent()
        do {
            let owner = await accountRecord()
            let proofs = files.proofs
            let (id, read, base) = try await Self.sharing(spot, in: folder, owner: owner?.account, proofs: proofs).get()
            var package = read
            let blob: @Sendable (String) -> Data? = { proofs.readBlob($0) ?? (try? Data(contentsOf: place.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName).appendingPathComponent($0))) }
            var shared: SharedSpot?
            if let base, SpotDigest(Array(base.last.files)).written == SpotDigest(package.releaseFiles).written {
                let page = SharedSpot(
                    file: try await Self.sharedPlace(named: spot.name).get(), symbol: spot.symbol, package: package,
                    author: await author(account: base.last.account, handle: base.last.handle), isReady: !package.needsCompile
                )
                shared = page
                if !page.isReady { await showShared(page) }
                package = try await Self.compiled(package).get()
                if (try? base.check(package.releaseFiles)) != nil { return try await send(package.proving(base, blob: blob), in: page, of: spot) }
            }
            guard let owner else {
                if shared?.isReady == false { closeSheet(moving: true) }
                return await setUpSharing(entry)
            }
            let allowed = unlocked?.publicKey == owner.key.publicKey ? unlocked : nil
            let asked = if let allowed { allowed } else { try await accountKey() }
            guard let key = asked else { return }
            let chain = try owner.chain(known: files.knownChains)
            let page = SharedSpot(
                file: try await Self.sharedPlace(named: spot.name).get(), symbol: spot.symbol, package: package,
                author: await author(account: chain.id, handle: owner.handle), isReady: !package.needsCompile
            )
            shared = page
            if !page.isReady { await showShared(page) }
            package = try await Self.compiled(package).get()
            let chop = await Self.readChop(files.chop(of: chain.id))
            let proof = try package.signed(spot: id, over: base, by: chain, key: key, handle: owner.handle, chop: chop?.hash)
            try await Self.keep(proof, blobs: package.files.filter { !SpotDigest.isBuilt($0.path) }.map(\.contents) + (chop?.blobs ?? []), in: proofs).get()
            claimHandle()
            try await send(package.proving(proof, blob: blob), in: page, of: spot)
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

    public func claimHandle() {
        guard let index = files.handles else { return }
        let store = files.account
        let chains = files.knownChains
        Task.detached(priority: .utility) { [weak self] in
            guard let record = try? store.record(), record.handle != nil else { return }
            do {
                try await index.claim(record, chains: chains)
            } catch {
                await self?.toast(.failure(Self.reason(error)))
            }
        }
    }

    private func author(account: String, handle: String?) async -> Author {
        let places = files
        return await Task.detached(priority: .userInitiated) { places.readAuthor(account: account, handle: handle) }.value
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
        let folder = files.chop(of: key.account ?? "")
        let chop = await Task.detached(priority: .userInitiated) { folder.read() }.value
        shareSetup = ShareSetup(
            entry: id, account: account, key: key, chop: chop, handle: AccountHandle.suggestion(from: NSFullUserName()),
            resume: { [weak self] key in await self?.resumeSharing(id, unlocked: key) },
            signedHandle: { [files] key in await Task.detached(priority: .userInitiated) { key.account.flatMap(files.readHandle(of:)) }.value }
        )
        await reload()
        open(ShareSetup.id)
    }

    private func resumeSharing(_ id: String, unlocked: AccountKey?) {
        guard let entry = entries.first(where: { $0.id == id }) else { return }
        Task { await shareSigned(entry, unlocked: unlocked) }
    }

    private func showShared(_ shared: SharedSpot) async {
        let places = files
        Task.detached(priority: .utility) { await places.refreshHandle(of: shared.author.account) }
        sharedSpot = shared
        await reload()
        open(SharedSpot.id)
    }

    @concurrent
    private nonisolated static func sharing(_ spot: Spot, in folder: SpotsFolder, owner: String?, proofs: Proofs) async -> Result<(String, SpotPackage, SpotProof?), Error> {
        Result {
            let place = spot.url.deletingLastPathComponent()
            let id = try SpotPackage.spotID(in: place)
            let package = try SpotPackage(sharing: spot, from: folder.scan()).sharing(only: Manifest(folder: place).share)
            let own = owner.flatMap { proofs.read(account: $0, spot: id) } ?? SpotProof(installedIn: place)
            let kept = own.map { [$0] } ?? [] + proofs.read(spot: id)
            let written = SpotDigest(package.releaseFiles).written
            return (id, package, kept.first { SpotDigest(Array($0.last.files)).written == written } ?? own)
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
        Account(store: files.account, allows: { [weak self] reason in await self?.allows(reason) ?? false }, chains: files.knownChains)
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
