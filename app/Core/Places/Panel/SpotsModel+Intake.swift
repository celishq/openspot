import Foundation
import Observation

extension SpotsModel {
    public func acceptsDrop(_ paths: [String], on id: String, in place: SheetPlace = .panel) -> Bool {
        let isOpenToDrops = place == .panel ? openSheetID == nil : runs.floating.contains(id)
        guard isOpenToDrops, !paths.isEmpty, runs.dragged.paths == paths, let spot = runsByID[id]?.spot else { return false }
        return spot.takes(Thing(files: runs.dragged))
    }

    private func read(_ paths: [String]) {
        incomingDrop.readPaths = paths
        incomingDrop.read?.cancel()
        if runs.dragged != FileKinds() { runs.dragged = FileKinds() }
        if incomingDrop.spot != nil { moveDrop { incomingDrop.spot = nil } }
        guard !paths.isEmpty else { return }
        let kinds = files.kinds
        let folder = folder.url
        incomingDrop.read = Task { [weak self] in
            let (kinds, drop) = await Self.read(paths, kinds, folder)
            guard !Task.isCancelled, let self, incomingDrop.readPaths == paths else { return }
            if let drop { moveDrop { incomingDrop.spot = drop } } else { runs.dragged = kinds }
        }
    }

    @concurrent
    private nonisolated static func read(_ paths: [String], _ kinds: @Sendable ([String]) -> FileKinds, _ folder: URL) async -> (FileKinds, SpotDrop?) {
        SpotPackage.isFile(paths) || SpotPackage.holdsSpot(paths) ? (FileKinds(), SpotDrop(paths: paths, folder: folder)) : (kinds(paths), nil)
    }

    public func dropsSpot(_ paths: [String]) -> Bool {
        SpotPackage.isFile(paths) || (paths == incomingDrop.readPaths && incomingDrop.spot != nil)
    }

    public func card(at point: CGPoint) -> String? {
        placements.first { $0.rect.contains(point) }.map { visible[$0.index].id }
    }

    public func takesDrag(_ id: String) -> Bool {
        openSheetID == nil && runs.takesDrag(id)
    }

    public func followDrag() {
        let paths = host.draggedPaths
        guard paths != incomingDrop.paths else { return }
        incomingDrop.paths = paths
        read(paths)
        moveDrop { incomingDrop.isPointerOver = host.isPointerOverDrop }
        incomingDrop.watch?.cancel()
        incomingDrop.watch = Task { [weak self] in
            while self?.host.isMouseDown == true {
                try? await Task.sleep(for: Self.dragWatchPause)
                if Task.isCancelled { return }
                if let self { moveDrop { incomingDrop.isPointerOver = host.isPointerOverDrop } }
            }
            try? await Task.sleep(for: Self.dropPause)
            guard !Task.isCancelled, let self else { return }
            endIncomingDrop()
            if panelOpener == .drag, isShown { host.dismiss() }
        }
    }

    public func dragOverHub(_ isOver: Bool) {
        asOnePress {
            if isOver != incomingDrop.isOverHub { incomingDrop.isOverHub = isOver }
            takeHubDrop()
        }
    }

    private func takeHubDrop() {
        let next = incomingDrop.isOverHub ? incomingDrop.spot : nil
        guard next != hubDrop else { return }
        change(.fade) { hubDrop = next }
    }

    public var spotDrop: SpotDrop? {
        incomingDrop.isPointerOver ? incomingDrop.spot : nil
    }

    private func moveDrop(_ write: () -> Void) {
        let old = spotDrop
        write()
        followSpotDrop(from: old)
        takeHubDrop()
    }

    func keepPanelAfterDrop() {
        incomingDrop.watch?.cancel()
        endIncomingDrop()
        incomingDrop.isSettling = true
        host.present()
    }

    private func endIncomingDrop() {
        if incomingDrop.isOverHub { incomingDrop.isOverHub = false }
        incomingDrop.paths = []
        read([])
        takeHubDrop()
    }

    public func drop(_ paths: [String], on id: String, in place: SheetPlace = .panel) -> Bool {
        let value = Thing(files: runs.dragged)
        guard acceptsDrop(paths, on: id, in: place) else { return false }
        if place == .panel, let entry = entry(id), entry.spot.dropActions(value).count > 1, let index = visible.firstIndex(where: { $0.id == id }) {
            asOnePress {
                endIncomingDrop()
                selection = .card(index)
                openMenu(on: Target(entry: entry, files: value))
            }
            return true
        }
        guard place == .panel else { return runsByID[id]?.drop(value) == true }
        guard give(value, to: id) else { return false }
        endIncomingDrop()
        return true
    }

    @discardableResult
    func give(_ value: Thing, to id: String, as name: String? = nil) -> Bool {
        guard let run = runsByID[id], let offer = run.spot.dropActions(value).first(where: { name == nil || $0.name == name }) else { return false }
        guard entry(id)?.spot.opensOnReturn == true else {
            let press = Press(offer.source)
            if !press.closes {
                incomingDrop.isSettling = true
                host.present()
            }
            close(on: press, shutsHub: true) { run.drop(value, as: name, closing: press) }
            return true
        }
        run.drop(value, as: name)
        presentSheet(of: id) {
            incomingDrop.isSettling = true
            host.present()
        }
        return true
    }

    public func dragOut(_ items: [SpotItem], of id: String) {
        asOnePress {
            guard let run = runsByID[id] else { return }
            run.dragged(items)
            let files = Set(run.list.shown.filter { $0.file != nil }.map(\.run))
            if runs.floating.contains(id), !files.isEmpty, files.isSubset(of: items.map(\.run)) { land(id) }
        }
    }

    public func prepareForDrag() {
        panelOpener = .drag
        if sessions.park.isParked { sessions.park.state = .shown }
        followDrag()
        guard openSheetID != nil, form?.draft.fileField == nil else { return }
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
            toast(.failure(SpotError.reason(of: error)))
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
        isReviewing || isFirstLaunch || incomingDrop.isSettling || isAsking || isHubOpen
    }

    public func holdFocusForDrop(_ holds: Bool) {
        incomingDrop.isSettling = holds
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
            if SetupFile.isFile(url.path) { return openSetup(url) }
            incomingDrop.watch?.cancel()
            endIncomingDrop()
            host.openStore(file: url)
            if urls.count > 1 { toast(.failure("Openspot opens one spot at a time.")) }
        }
    }

    var hostedSpots: [Spot] {
        [reviewed?.spot, accountSheet?.spot, sharedSpot?.spot, setupReview?.spot].compactMap { $0 }
    }

    public func endHostedSheets(atHide: Bool = false) {
        guard !hostedSpots.isEmpty else { return }
        let kept = atHide && accountSheet?.asksOwnKey == true ? accountSheet : nil
        reviewed = nil
        accountSheet = kept
        sharedSpot = nil
        setupReview = nil
        Task {
            await kept?.forgetWords()
            await reload()
            if kept != nil { runsByID[AccountSheet.id]?.show(need: .change) }
        }
    }
}
