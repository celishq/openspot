import Foundation

extension SpotPackage {
    func stage(in place: URL) throws {
        try add(to: place)
        guard let proof else { return }
        Proofs(url: place.appendingPathComponent(StoreSource.chopsName, isDirectory: true)).keepChops(of: proof) { blobs[$0] }
    }
}
