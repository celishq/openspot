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
            let history = Self.history(of: places.readProof(of: own.spot), beside: own.spot, in: places, now: now)
            let date = own.revision?.day(now: now)
            let files = Self.files(review?.lines, beside: own.spot)
            return StorePage(
                id: id, spot: own.spot, from: from, readme: text, shown: text.blocks(under: own.spot.name),
                trust: review?.lines ?? [], sentences: review?.sentences ?? [], button: button, samples: SpotSamples.read(of: own.spot),
                files: files, history: history, facts: StoreFacts(history: history, date: date, files: files, trust: review?.lines ?? []), signer: places.readSigner(of: own.spot), isFile: false, link: nil
            )
        case .source(let chosen):
            guard let source = Store.sources(in: places, config: config, opened: opened).first(where: { $0 == chosen }),
                  let spot = source.spots().first(where: { $0.id == id })?.spots.first else { return nil }
            let spotFolder = spot.url.deletingLastPathComponent()
            let lacksTools = !(await tools.hasTools())
            let isCard = source.relay != nil && RelayCopy.isCard(spotFolder)
            let review = isCard ? nil : try? ReviewSpot(
                spot: SpotPackage(paths: [spotFolder.lastPathComponent], in: spotFolder.deletingLastPathComponent()), folder: folder.url, core: folder.core,
                lacksTools: lacksTools, chains: places.knownChains
            )
            let text = Self.readme(beside: spot)
            let isInstalled = own.map { places.readsInstalled(spot, of: source, as: $0) } ?? false
            let signedProof = SpotProof(installedIn: spotFolder)
            let history = Self.history(of: signedProof, beside: spot, in: places, now: now)
            let date = (try? SpotRevisions.kept.revision(of: spotFolder))?.day(now: now)
            let files = Self.files(review?.lines, beside: spot)
            var page = StorePage(
                id: id, spot: spot, from: "From \(source.from)",
                readme: text, shown: text.blocks(under: spot.name), trust: review?.lines ?? [], sentences: review?.sentences ?? [], button: !isInstalled ? .install : button == .locked ? .installed : button,
                samples: SpotSamples.read(of: spot),
                files: files, history: history, facts: StoreFacts(history: history, date: date, files: files, trust: review?.lines ?? []), signer: signedProof.map { places.readAuthor(account: $0.author.account, handle: $0.author.handle).name }, isFile: source.isFile,
                link: source.link(of: spotFolder)
            )
            page.isCard = isCard
            return page
        }
    }

    private static func history(of proof: SpotProof?, beside spot: Spot, in places: AppPlaces, now: Date) -> SignedHistory {
        guard let proof else { return .unsigned }
        return proof.history(of: places.readAuthors(of: proof, staged: StoreSource.chops(beside: spot.url.deletingLastPathComponent())), now: now)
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
        if case .github(let store, _) = origin { return StoreSource.github(store).name }
        if case .relay = origin { return places.lock.relayStore(for: origin)?.name ?? places.defaultStore(in: config).name }
        let folder = URL(fileURLWithPath: entry.source).standardizedFileURL.deletingLastPathComponent()
        return places.foundStores(in: config).first { $0.url.path == folder.path }?.name ?? folder.lastPathComponent
    }
}
