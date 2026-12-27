import Foundation

extension StorePlace {
    @concurrent
    func readPage(_ id: String, in places: AppPlaces, opened: StoreSource?, tools: SwiftBuild, now: Date) async -> SpotPage? {
        let config = places.config.read()
        let folder = places.spots
        let own = SpotCatalog(places: places, config: config, stores: []).read(only: id).first { $0.isAdded }
        switch self {
        case .mine:
            guard let own else { return nil }
            let review = (try? folder.scan()).flatMap { try? ReviewSpot(spot: SpotPackage(sharing: own.spot, from: $0), folder: folder.url, core: folder.core) }
            let history = Self.history(of: own.isCore ? nil : places.readProof(of: own.spot), beside: own.spot, in: places, now: now)
            return SpotPage(id: id, spot: own.spot, review: review, copy: own.copy, history: history, revision: own.revision, drawsViews: true, now: now)
        case .source(let chosen):
            guard let source = Store.sources(in: places, config: config, opened: opened).first(where: { $0 == chosen }),
                  let spot = source.spots().first(where: { $0.id == id })?.spots.first else { return nil }
            let lacksTools = !(await tools.hasTools())
            let isCard = source.relay != nil && RelayStore.isCard(spot.folder)
            let review = isCard ? nil : try? ReviewSpot(
                spot: SpotPackage(paths: [spot.folder.lastPathComponent], in: spot.folder.deletingLastPathComponent()), folder: folder.url, core: folder.core,
                lacksTools: lacksTools, chains: places.knownChains
            )
            let history = Self.history(of: SpotProof(installedIn: spot.folder), beside: spot, in: places, now: now)
            return SpotPage(
                id: id, spot: spot, review: review, copy: places.readCopy(of: spot, in: source, as: own), history: history,
                revision: try? SpotRevisions.kept.revision(of: spot.folder), isCard: isCard, now: now
            )
        }
    }

    private static func history(of proof: SpotProof?, beside spot: Spot, in places: AppPlaces, now: Date) -> SignedHistory {
        guard let proof else { return .unsigned }
        return proof.history(of: places.readAuthors(of: proof, staged: StoreSource.chops(beside: spot.folder)), now: now)
    }
}
