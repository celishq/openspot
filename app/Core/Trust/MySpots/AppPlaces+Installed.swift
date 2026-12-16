import Foundation

extension AppPlaces {
    func readsInstalled(_ spot: Spot, of source: StoreSource, as own: SpotCatalog.Item) -> Bool {
        if own.origin == .core || (own.copy == .update && source.relay != nil) { return true }
        let folder = spot.url.deletingLastPathComponent()
        let offered = SpotProof(installedIn: folder).map { SpotDigest(Array($0.last.files)).written } ?? SpotPackage.written(at: folder)
        return SpotPackage.written(at: own.spot.url.deletingLastPathComponent()) == offered
    }

    func readsSameSigner(_ own: Spot, as proof: SpotProof?) -> Bool {
        let mine = readProof(of: own)?.owner.id
        guard mine == nil, let proof else { return mine == proof?.owner.id }
        return proofs.read(account: proof.owner.id, spot: proof.last.spot) != nil
    }
}
