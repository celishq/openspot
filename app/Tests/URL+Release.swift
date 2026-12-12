import Foundation
@testable import OpenspotCore

extension URL {
    func release(_ id: String, _ body: String, toml: String) throws {
        let folder = appendingPathComponent("\(id).spot")
        let script = folder.appendingPathComponent("\(id).sh")
        try body.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        try toml.naming(main: "\(id).sh").write(to: folder.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let date = Date(timeIntervalSince1970: 1_953_374_400)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: folder.appendingPathComponent("spot.toml").path)
        if SpotProof(installedIn: folder) != nil { try folder.signSpot(at: date) }
    }
}
