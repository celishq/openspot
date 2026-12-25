import Foundation

extension AppPlaces {
    func readCopy(of spot: Spot, in source: StoreSource, as own: SpotCatalog.Item?) -> SpotCopy {
        guard let own else { return .missing }
        let offered = SpotProof(installedIn: spot.folder)
        if own.copy == .core { return own.copy }
        if own.copy == .update, source.relay != nil, let offered, SpotProof(installedIn: own.spot.folder).map({ SpotListing($0) == SpotListing(offered) }) ?? true { return own.copy }
        guard let yours = SpotPackage.written(at: own.spot.folder) else { return .missing }
        return (offered?.signs(yours) ?? (SpotPackage.written(at: spot.folder) == yours)) ? .same : .missing
    }

    func readsSameSigner(_ own: Spot, as proof: SpotProof?) -> Bool {
        let mine = readProof(of: own)?.owner.id
        guard mine == nil, let proof else { return mine == proof?.owner.id }
        return proofs.read(account: proof.owner.id, spot: proof.last.spot) != nil
    }
}
