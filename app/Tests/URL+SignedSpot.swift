import Foundation
@testable import OpenspotCore

extension URL {
    @discardableResult
    func signSpot(over base: SpotProof? = nil, words: [String] = SpotPackage.testWords, spot: String = "t1") throws -> SpotProof {
        let manager = FileManager.default
        let names = (manager.enumerator(atPath: path)?.allObjects as? [String] ?? []).filter { name in
            var isFolder: ObjCBool = false
            return !name.split(separator: "/").contains { $0.hasPrefix(".") } && manager.fileExists(atPath: appendingPathComponent(name).path, isDirectory: &isFolder) && !isFolder.boolValue
        }
        let files = try names.sorted().map { name in
            SpotPackage.File(path: "spot.spot/\(name)", isExecutable: manager.isExecutableFile(atPath: appendingPathComponent(name).path), contents: try Data(contentsOf: appendingPathComponent(name)))
        }
        let proof = try SpotPackage(naming: files).signed(
            spot: spot, over: base ?? SpotProof(installedIn: self), by: AccountChain.derive(from: words, through: 0), key: AccountKey(words: words), handle: "tester@handles.test"
        )
        let place = appendingPathComponent(SpotProof.folder, isDirectory: true)
        try manager.createDirectory(at: place, withIntermediateDirectories: true)
        try Data(proof.text.utf8).write(to: place.appendingPathComponent(SpotProof.fileName))
        return proof
    }
}
