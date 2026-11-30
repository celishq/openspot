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
            let from = own.origin == .core ? "From Openspot" : entry.map { "From \(Self.name(ofSource: $0, in: places, config: config))" } ?? "Yours"
            let text = Self.readme(beside: own.spot)
            return StorePage(
                id: id, spot: own.spot, from: from, updated: own.version?.updatedLine(now: now), readme: text.lines, shown: text.shown,
                trust: review?.lines ?? [], uses: Self.uses(of: own.spot), button: button, hasSample: SpotSample.exists(for: own.spot, runsScript: true), runsSample: true,
                preview: StorePreview(of: own.spot), files: Self.files(review?.lines, beside: own.spot), signer: Self.signer(beside: own.spot, in: places), isFile: false
            )
        case .source(let chosen):
            guard let source = Store.sources(in: places, config: config, opened: opened).first(where: { $0 == chosen }),
                  let spot = source.spots().first(where: { $0.id == id })?.spots.first else { return nil }
            let spotFolder = spot.url.deletingLastPathComponent()
            let lacksTools = source.isBuiltIn ? false : !(await swift.hasTools())
            let review = try? ReviewSpot(
                spot: SpotPackage(paths: [spotFolder.lastPathComponent], in: spotFolder.deletingLastPathComponent()), folder: folder.url, core: folder.core,
                lacksTools: lacksTools
            )
            let text = Self.readme(beside: spot)
            return StorePage(
                id: id, spot: spot, from: "From \(source.from)", updated: (try? SpotVersion(of: spotFolder))?.updatedLine(now: now),
                readme: text.lines, shown: text.shown, trust: review?.lines ?? [], uses: Self.uses(of: spot), button: button == .locked ? .installed : button,
                hasSample: SpotSample.exists(for: spot, runsScript: false), runsSample: false, preview: StorePreview(of: spot),
                files: Self.files(review?.lines, beside: spot), signer: Self.signer(beside: spot, in: places), isFile: source.isFile
            )
        }
    }

    private static func signer(beside spot: Spot, in places: AppPlaces) -> StoreSigner? {
        let folder = spot.url.deletingLastPathComponent()
        guard let release = ReleaseLog(installed: folder.lastPathComponent, in: folder.deletingLastPathComponent())?.last,
              let data = Data(hex: release.publicKey) else { return nil }
        let npub = Bech32.encode("npub", data)
        return StoreSigner(npub: npub, handle: release.handle, chop: places.chop(of: npub).read())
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
