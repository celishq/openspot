import Foundation
import Security

extension Manifest {
    public static func spotID(in folder: URL) throws -> String {
        if let id = Manifest(folder: folder).id { return id }
        var bytes = [UInt8](repeating: 0, count: 8)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let id = String(ZBase32.encode(Data(bytes)).prefix(SpotPackage.idLength))
        try prepend("id", id, in: folder)
        return id
    }

    public static func nameMain(of script: URL) throws {
        let folder = script.deletingLastPathComponent()
        guard folder.pathExtension == SpotPackage.fileExtension, Manifest(folder: folder).main == nil,
              script.deletingPathExtension().lastPathComponent == folder.deletingPathExtension().lastPathComponent
        else { return }
        try prepend(mainKey, script.lastPathComponent, in: folder)
    }

    static func prepend(_ key: String, _ value: String, in folder: URL) throws {
        let file = folder.appendingPathComponent(fileName)
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        try Data("\(key) = \(ConfigDocument.Value.string(value).text)\n\(text)".utf8).write(to: file, options: .atomic)
    }
}
