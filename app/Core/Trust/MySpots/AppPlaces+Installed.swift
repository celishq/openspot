import Foundation

extension AppPlaces {
    func readsInstalled(_ spot: Spot, of source: StoreSource, as own: SpotCatalog.Item) -> Bool {
        if own.origin == .core || (own.copy == .update && source.relay != nil) { return true }
        guard let yours = SpotPackage.written(at: own.spot.folder) else { return false }
        return SpotProof(installedIn: spot.folder)?.signs(yours) ?? (SpotPackage.written(at: spot.folder) == yours)
    }

    func readsSameSigner(_ own: Spot, as proof: SpotProof?) -> Bool {
        let mine = readProof(of: own)?.owner.id
        guard mine == nil, let proof else { return mine == proof?.owner.id }
        return proofs.read(account: proof.owner.id, spot: proof.last.spot) != nil
    }
}
