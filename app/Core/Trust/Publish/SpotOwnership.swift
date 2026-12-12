import Foundation

public enum SpotOwnership: Equatable, Sendable {
    case yours
    case shipped
    case others

    init(proof: SpotProof?, isShipped: Bool, isEdited: Bool, account: String?) {
        if isShipped {
            self = .shipped
        } else if isEdited || proof?.releases.first.map({ $0.account == account }) ?? true {
            self = .yours
        } else {
            self = .others
        }
    }

    static func read(_ spot: Spot, proof: SpotProof?, account: String?, in folder: SpotsFolder) -> SpotOwnership {
        let isEdited = proof.map { SpotDigest(Array($0.last.files)).written != SpotPackage.written(at: spot.url.deletingLastPathComponent()) } ?? false
        return SpotOwnership(proof: proof, isShipped: folder.isCore(spot) || folder.ships(id: SpotsFolder.coreID(of: spot)), isEdited: isEdited, account: account)
    }
}
