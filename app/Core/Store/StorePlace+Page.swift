import Foundation

extension StorePlace {
    @concurrent
    func readPage(_ id: String, in places: AppPlaces, opened: StoreSource?, swift: SwiftProgram, now: Date) async -> StorePage? {
        let config = places.config.read()
        let folder = places.spots
        let own = SpotCatalog(places: places, config: config, stores: []).items.first { $0.id == id && $0.isAdded }
        let button = StoreButton(of: own)
        switch self {
        case .mine:
            guard let own else { return nil }
            let review = (try? folder.scan()).flatMap { try? ReviewSpot(spot: SpotPackage(sharing: own.spot, from: $0), folder: folder.url, core: folder.core) }
            let entry = own.origin == .core ? nil : (try? places.lock.entries())?.first { $0.holds(id) }
            let from = own.origin == .core ? "" : entry.map { "From \(Self.name(ofSource: $0, in: places, config: config))" } ?? "Yours"
            let text = Self.readme(beside: own.spot)
            let proof = Self.signed(beside: own.spot, in: places, now: now)
            let samples = SpotSample.read(of: own.spot)
            let preview = StorePreview(face: samples.first?.frame.face ?? .empty, spot: own.spot)
            let shots = StoreShot.all(of: samples)
            return StorePage(
                id: id, spot: own.spot, from: from, updated: own.revision?.updatedLine(now: now), readme: text.lines, shown: text.shown,
                trust: review?.lines ?? [], uses: Self.uses(of: own.spot), button: button, samples: samples,
                shots: shots, mainShot: StoreShot.main(of: shots, size: preview.size), preview: preview, files: Self.files(review?.lines, beside: own.spot), authors: proof.authors, runs: proof.runs, releases: proof.releases, isFile: false
            )
        case .source(let chosen):
            guard let source = Store.sources(in: places, config: config, opened: opened).first(where: { $0 == chosen }),
                  let spot = source.spots().first(where: { $0.id == id })?.spots.first else { return nil }
            let spotFolder = spot.url.deletingLastPathComponent()
            let lacksTools = source.isBuiltIn ? false : !(await swift.hasTools())
            let review = try? ReviewSpot(
                spot: SpotPackage(paths: [spotFolder.lastPathComponent], in: spotFolder.deletingLastPathComponent()), folder: folder.url, core: folder.core,
                lacksTools: lacksTools, chains: places.knownChains
            )
            let text = Self.readme(beside: spot)
            let proof = Self.signed(beside: spot, in: places, now: now)
            let samples = SpotSample.read(of: spot)
            let preview = StorePreview(face: samples.first?.frame.face ?? .empty, spot: spot)
            let shots = StoreShot.all(of: samples)
            return StorePage(
                id: id, spot: spot, from: "From \(source.from)", updated: (try? SpotRevision(of: spotFolder))?.updatedLine(now: now),
                readme: text.lines, shown: text.shown, trust: review?.lines ?? [], uses: Self.uses(of: spot), button: button == .locked ? .installed : button,
                samples: samples, shots: shots, mainShot: StoreShot.main(of: shots, size: preview.size), preview: preview,
                files: Self.files(review?.lines, beside: spot), authors: proof.authors, runs: proof.runs, releases: proof.releases, isFile: source.isFile
            )
        }
    }

    private static func signed(beside spot: Spot, in places: AppPlaces, now: Date) -> (authors: [Author], runs: [SignedRun], releases: [SignedRelease]) {
        let folder = spot.url.deletingLastPathComponent()
        guard let proof = SpotProof(installedIn: folder) else { return ([], [], []) }
        let authors = places.readAuthors(of: proof, staged: StoreSource.chops(beside: folder))
        return (authors, proof.runs(of: authors, now: now), proof.releases(of: authors, now: now))
    }

    private static func uses(of spot: Spot) -> [SpotStanding.UseNeeds] {
        SpotStanding(spot, written: KeptCalls.shared.read(spot), statuses: [:], last: [:], refused: [:]).uses
    }

    private static func files(_ lines: [ReviewLine]?, beside spot: Spot) -> [StoreFile] {
        StoreFile.read(lines?.first(where: \.isFiles)?.words ?? [], in: spot.url.deletingLastPathComponent().deletingLastPathComponent())
    }

    private static func readme(beside spot: Spot) -> (lines: [String], shown: [StoreReadmeLine]) {
        let lines = SpotReadme.lines(at: SpotReadme.url(beside: spot.url))
        let shown = StoreReadmeLine.paragraphs(lines)
        return (lines, shown.first == .heading(level: 1, text: spot.name) ? Array(shown.dropFirst()) : shown)
    }

    private static func name(ofSource entry: SpotLock.Entry, in places: AppPlaces, config: Config) -> String {
        let origin = places.lock.origin(of: entry)
        if origin.isBuiltIn, let builtIn = places.builtInStore { return builtIn.name }
        if case .github(let store, _) = origin { return StoreSource.github(store).name }
        let folder = URL(fileURLWithPath: entry.source).standardizedFileURL.deletingLastPathComponent()
        return places.foundStores(in: config).first { $0.url.path == folder.path }?.name ?? folder.lastPathComponent
    }
}
