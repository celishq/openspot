import Foundation
import Observation

extension SpotsModel {
    public func acceptsDrop(_ paths: [String], on id: String, in place: SheetPlace = .panel) -> Bool {
        let isOpenToDrops = place == .panel ? openSheetID == nil : runs.floating.contains(id)
        guard isOpenToDrops, !paths.isEmpty, runs.dragged.paths == paths, let spot = sheets[id]?.spot else { return false }
        return spot.takes(Subject(files: runs.dragged))
    }

    private func read(_ paths: [String]) {
        readPaths = paths
        dragRead?.cancel()
        if runs.dragged != FileKinds() { runs.dragged = FileKinds() }
        if draggedSpot != nil { moveDrop { draggedSpot = nil } }
        guard !paths.isEmpty else { return }
        let kinds = files.kinds
        let folder = folder.url
        dragRead = Task { [weak self] in
            let (kinds, drop) = await Self.read(paths, kinds, folder)
            guard !Task.isCancelled, let self, readPaths == paths else { return }
            if let drop { moveDrop { draggedSpot = drop } } else { runs.dragged = kinds }
        }
    }

    @concurrent
    private nonisolated static func read(_ paths: [String], _ kinds: @Sendable ([String]) -> FileKinds, _ folder: URL) async -> (FileKinds, SpotDrop?) {
        SpotPackage.isFile(paths) ? (FileKinds(), SpotDrop(paths: paths, folder: folder)) : (kinds(paths), nil)
    }

    public func card(at point: CGPoint) -> String? {
        placements.first { $0.rect.contains(point) }.map { visible[$0.index].id }
    }

    public func takesDrag(_ id: String) -> Bool {
        openSheetID == nil && runs.takesDrag(id)
    }

    public func followDrag() {
        let paths = host.draggedPaths
        guard paths != dragPaths else { return }
        dragPaths = paths
        read(paths)
        moveDrop { isPointerOverDrop = host.isPointerOverDrop }
        dragWatch?.cancel()
        dragWatch = Task { [weak self] in
            while self?.host.isMouseDown == true {
                try? await Task.sleep(for: Self.dragWatchPause)
                if Task.isCancelled { return }
                if let self { moveDrop { isPointerOverDrop = host.isPointerOverDrop } }
            }
            try? await Task.sleep(for: Self.dropPause)
            guard !Task.isCancelled, let self else { return }
            endDrag()
            if isOpenForDrag, isShown { host.dismiss() }
        }
    }

    public var spotDrop: SpotDrop? {
        isPointerOverDrop ? draggedSpot : nil
    }

    private func moveDrop(_ write: () -> Void) {
        let old = spotDrop
        write()
        followSpotDrop(from: old)
    }

    private func endDrag() {
        dragPaths = []
        read([])
    }

    public func drop(_ paths: [String], on id: String, in place: SheetPlace = .panel) -> Bool {
        guard acceptsDrop(paths, on: id, in: place), sheets[id]?.drop(Subject(files: runs.dragged)) == true else { return false }
        guard place == .panel else { return true }
        endDrag()
        settleGive(on: id)
        return true
    }

    func settleGive(on id: String) {
        guard entry(id)?.spot.opensOnReturn == true else {
            if isShown { host.dismiss() }
            return
        }
        presentSheet(of: id) {
            isSettlingDrop = true
            host.present()
        }
    }

    public func dragOut(_ items: [SpotItem], of id: String) {
        asOnePress {
            guard let sheet = sheets[id] else { return }
            sheet.dragged(items)
            let files = Set(sheet.list.shown.filter { $0.file != nil }.map(\.run))
            if runs.floating.contains(id), !files.isEmpty, files.isSubset(of: items.map(\.run)) { land(id) }
        }
    }

    public func prepareForDrag() {
        isOpenForDrag = true
        if park.isParked { park.state = .shown }
        followDrag()
        guard openSheetID != nil else { return }
        closeSheet(moving: false)
    }

    @discardableResult
    public func review(spot id: String) async -> Bool {
        let wasShown = isShown
        let open = flow.current
        do {
            guard let review = try await Self.review(spot: id, in: folder).get() else { return false }
            guard isShown == wasShown, flow.current == open else { return true }
            closeSheet(moving: isShown)
            show(review)
        } catch {
            toast(.failure(Self.reason(error)))
        }
        return true
    }

    @concurrent
    private nonisolated static func review(spot id: String, in folder: SpotsFolder) async -> Result<ReviewSpot?, Error> {
        Result {
            let scan = try folder.scan()
            guard let command = scan.spots.first(where: { folder.isCore($0) && SpotsFolder.coreID(of: $0) == id }) else { return nil }
            return try ReviewSpot(spot: SpotPackage(sharing: command, from: scan), folder: folder.url, core: folder.core)
        }
    }

    private func show(_ review: ReviewSpot) {
        let moves = isShown
        reviewed = review
        host.present()
        pushFirst(review.spot.id, moving: moves)
    }

    public var reviewDrop: SpotDrop? {
        reviewed.map(SpotDrop.init(reviewing:))
    }

    public var holdsFocus: Bool {
        isReviewing || isFirstLaunch || isSettlingDrop || isAsking
    }

    public var isReviewing: Bool {
        reviewed != nil
    }

    public func pasteSpot() -> Bool {
        let paths = host.pastedPaths
        guard form == nil, SpotPackage.isFile(paths) else { return false }
        openInStore(paths.map { URL(fileURLWithPath: $0) })
        return true
    }

    public func openInStore(_ urls: [URL]) {
        asOnePress {
            guard let url = urls.first else { return }
            dragWatch?.cancel()
            endDrag()
            host.openStore(file: url)
            if urls.count > 1 { toast(.failure("Openspot opens one spot at a time.")) }
        }
    }

    public func endHostedSheets() {
        guard reviewed != nil || shareSetup != nil || sharedSpot != nil else { return }
        reviewed = nil
        shareSetup = nil
        sharedSpot = nil
        Task { await reload() }
    }

    public func share(_ entry: Entry) {
        Task { await shareSigned(entry) }
    }

    func shareSigned(_ entry: Entry) async {
        let spot = entry.spot
        guard let signer = await accountRecord() else { return await setUpSharing(entry) }
        do {
            let package = try await Self.package(sharing: spot, in: folder).get()
            guard let key = try await accountKey() else { return }
            let file = try await Self.sharedPlace(named: spot.name).get()
            let owner = await accountRecord() ?? signer
            let chops = files.chop(of: owner.key.npub)
            let chop = await Task.detached(priority: .userInitiated) { chops.read() }.value
            var shared = SharedSpot(file: file, symbol: spot.symbol, package: package, signer: owner, chop: chop, isReady: !package.needsCompile)
            if !shared.isReady { await showShared(shared) }
            let released = try await release(package, by: key, handle: owner.handle)
            try await Self.zipped(released, to: file).get()
            if let last = released.releases?.last, last.publicKey != key.publicKey, let data = Data(hex: last.publicKey) {
                let npub = Bech32.encode("npub", data)
                let folder = files.chop(of: npub)
                shared.author = StoreSigner(npub: npub, handle: last.handle, chop: await Task.detached(priority: .userInitiated) { folder.read() }.value)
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
        let account = Account(store: files.account, allows: { [weak self] reason in await self?.allows(reason) ?? false })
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
}
