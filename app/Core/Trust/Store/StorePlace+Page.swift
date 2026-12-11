import Foundation

extension StorePlace {
    @concurrent
    func readPage(_ id: String, in places: AppPlaces, opened: StoreSource?, tools: SwiftBuild, now: Date) async -> StorePage? {
        let config = places.config.read()
        let folder = places.spots
        let own = SpotCatalog(places: places, config: config, stores: []).read(only: id).first { $0.isAdded }
        let button = StoreButton(of: own)
        switch self {
        case .mine:
            guard let own else { return nil }
            let review = (try? folder.scan()).flatMap { try? ReviewSpot(spot: SpotPackage(sharing: own.spot, from: $0), folder: folder.url, core: folder.core) }
            let entry = own.origin == .core ? nil : (try? places.lock.entries())?.first { $0.holds(id) }
            let from = own.origin == .core ? "" : entry.map { "From \(Self.name(ofSource: $0, in: places, config: config))" } ?? "Yours"
            let text = Self.readme(beside: own.spot)
            let proof = Self.signed(places.readProof(of: own.spot), beside: own.spot, in: places, now: now)
            return StorePage(
                id: id, spot: own.spot, from: from, updated: own.revision?.updatedLine(now: now), readme: text, shown: text.blocks(under: own.spot.name),
                trust: review?.lines ?? [], sentences: review?.sentences ?? [], button: button, samples: SpotSamples.read(of: own.spot),
                files: Self.files(review?.lines, beside: own.spot), authors: proof.authors, runs: proof.runs, releases: proof.releases, signer: places.readSigner(of: own.spot), isFile: false, link: nil
            )
        case .source(let chosen):
            guard let source = Store.sources(in: places, config: config, opened: opened).first(where: { $0 == chosen }),
                  let spot = source.spots().first(where: { $0.id == id })?.spots.first else { return nil }
            let spotFolder = spot.url.deletingLastPathComponent()
            let lacksTools = source.isBuiltIn ? false : !(await tools.hasTools())
            let card = SpotProof(installedIn: spotFolder) == nil
                ? source.relay?.listing(named: spotFolder.lastPathComponent).flatMap { try? StoreRelease(event: NostrEvent(line: $0.line)) } : nil
            let review = card != nil ? nil : try? ReviewSpot(
                spot: SpotPackage(paths: [spotFolder.lastPathComponent], in: spotFolder.deletingLastPathComponent()), folder: folder.url, core: folder.core,
                lacksTools: lacksTools, chains: places.knownChains
            )
            let text = Self.readme(beside: spot)
            let signedProof = card?.proof ?? SpotProof(installedIn: spotFolder)
            let proof = Self.signed(signedProof, beside: spot, in: places, now: now)
            var page = StorePage(
                id: id, spot: spot, from: "From \(source.from)", updated: (try? SpotRevisions.kept.revision(of: spotFolder))?.updatedLine(now: now),
                readme: text, shown: text.blocks(under: spot.name), trust: review?.lines ?? [], sentences: review?.sentences ?? [], button: button == .locked ? .installed : button,
                samples: SpotSamples.read(of: spot),
                files: Self.files(review?.lines, beside: spot), authors: proof.authors, runs: proof.runs, releases: proof.releases, signer: signedProof.map { places.readAuthor(account: $0.author.account, handle: $0.author.handle).name }, isFile: source.isFile,
                link: source.link(of: spotFolder)
            )
            page.isCard = card != nil
            return page
        }
    }

    private static func signed(_ proof: SpotProof?, beside spot: Spot, in places: AppPlaces, now: Date) -> (authors: [Author], runs: [SignedRun], releases: [SignedRelease]) {
        let folder = spot.url.deletingLastPathComponent()
        guard let proof else { return ([], [], []) }
        let authors = places.readAuthors(of: proof, staged: StoreSource.chops(beside: folder))
        return (authors, proof.runs(of: authors, now: now), proof.releases(of: authors, now: now))
    }

    private static func files(_ lines: [ReviewLine]?, beside spot: Spot) -> [StoreFile] {
        StoreFile.read(lines?.first(where: \.isFiles)?.words ?? [], in: spot.url.deletingLastPathComponent().deletingLastPathComponent())
    }

    private static func readme(beside spot: Spot) -> Readme {
        let url = Readme.url(beside: spot.url)
        return Readme(Readme.read(at: url), in: url.deletingLastPathComponent())
    }

    private static func name(ofSource entry: SpotLock.Entry, in places: AppPlaces, config: Config) -> String {
        let origin = places.lock.origin(of: entry)
        if origin.isBuiltIn, let builtIn = places.builtInStore { return builtIn.name }
        if case .github(let store, _) = origin { return StoreSource.github(store).name }
        if case .store = origin { return places.relayStore(in: config).name }
        let folder = URL(fileURLWithPath: entry.source).standardizedFileURL.deletingLastPathComponent()
        return places.foundStores(in: config).first { $0.url.path == folder.path }?.name ?? folder.lastPathComponent
    }
}
