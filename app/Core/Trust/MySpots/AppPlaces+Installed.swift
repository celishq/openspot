import Foundation

extension AppPlaces {
    func readCopy(of spot: Spot, in source: StoreSource, as own: SpotCatalog.Item?) -> SpotCopy {
        guard let own else { return .missing }
        if own.copy == .core || (own.copy == .update && source.relay != nil) { return own.copy }
        guard let yours = SpotPackage.written(at: own.spot.folder) else { return .missing }
        return (SpotProof(installedIn: spot.folder)?.signs(yours) ?? (SpotPackage.written(at: spot.folder) == yours)) ? .same : .missing
    }

    func readsSameSigner(_ own: Spot, as proof: SpotProof?) -> Bool {
        let mine = readProof(of: own)?.owner.id
        guard mine == nil, let proof else { return mine == proof?.owner.id }
        return proofs.read(account: proof.owner.id, spot: proof.last.spot) != nil
    }
}
