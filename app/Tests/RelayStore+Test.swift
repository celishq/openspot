import Foundation
@testable import OpenspotCore

extension RelayStore {
    func keepEachSpot(checked: Date = Date()) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".spot") }.sorted()
        for name in names {
            let spot = folder.appendingPathComponent(name, isDirectory: true)
            try spot.signSpot()
            try FileManager.default.createDirectory(at: spot.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.blobsName), withIntermediateDirectories: true)
        }
        let record = RelayStore.Record(relay: relay.absoluteString, blossom: blossom.absoluteString, listings: names.map { StoreListing(folder: $0, event: FileHash.hex(of: Data($0.utf8))) }, checked: checked)
        try JSONEncoder().encode(record).write(to: folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent).json"))
    }
}
