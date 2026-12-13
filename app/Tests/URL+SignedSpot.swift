import Foundation
@testable import OpenspotCore

extension URL {
    @discardableResult
    func signSpot(over base: SpotProof? = nil, words: [String] = DemoAccount.alice.words, spot: String = "t1", at date: Date = Date()) throws -> SpotProof {
        let manager = FileManager.default
        let names = (manager.enumerator(atPath: path)?.allObjects as? [String] ?? []).filter { name in
            var isFolder: ObjCBool = false
            return !name.split(separator: "/").contains { $0.hasPrefix(".") } && manager.fileExists(atPath: appendingPathComponent(name).path, isDirectory: &isFolder) && !isFolder.boolValue
        }
        let files = try names.sorted().map { name in
            SpotPackage.File(path: "spot.spot/\(name)", isExecutable: manager.isExecutableFile(atPath: appendingPathComponent(name).path), contents: try Data(contentsOf: appendingPathComponent(name)))
        }
        guard let proof = try SpotPackage(naming: files).proven(spot: spot, words: words, over: base ?? SpotProof(installedIn: self), at: date).proof else { throw SpotError.fault("The spot is not signed.") }
        let place = appendingPathComponent(SpotProof.folder, isDirectory: true)
        try manager.createDirectory(at: place, withIntermediateDirectories: true)
        try Data(proof.text.utf8).write(to: place.appendingPathComponent(SpotProof.fileName))
        return proof
    }
}
