import Foundation

public struct ChopFiles: Equatable, Sendable {
    public static let fileName = "chop.json"
    public static let limit = 512_000
    static let names = [ChopFolder.settingsName, ChopFolder.shapeName, ChopFolder.bodyName, ChopFolder.maskName] + ChopFolder.artNames

    public let hashes: [String: String]

    init?(json: Data) {
        guard let hashes = (try? JSONSerialization.jsonObject(with: json)) as? [String: String], !hashes.isEmpty,
              hashes.allSatisfy({ Self.names.contains($0.key) && $0.value.hasPrefix(BLAKE3.prefix) }) else { return nil }
        self.hashes = hashes
    }

    public static func read(_ folder: ChopFolder) -> (files: ChopFiles, hash: String, blobs: [Data])? {
        var found = names.compactMap { name in (try? Data(contentsOf: folder.url.appendingPathComponent(name))).map { (name, $0) } }
        if found.reduce(0, { $0 + $1.1.count }) > limit { found = found.filter { $0.0 == ChopFolder.settingsName } }
        let hashes = Dictionary(found.map { ($0.0, BLAKE3.name(of: $0.1)) }, uniquingKeysWith: { first, _ in first })
        guard let json = try? JSONSerialization.data(withJSONObject: hashes, options: [.sortedKeys]), let files = ChopFiles(json: json) else { return nil }
        return (files, BLAKE3.name(of: json), [json] + found.map(\.1))
    }

    public static func write(_ hash: String, blob: (String) -> Data?, to folder: URL) -> Bool {
        guard let json = blob(hash), BLAKE3.name(of: json) == hash, let files = ChopFiles(json: json) else { return false }
        var contents: [(String, Data)] = []
        for (name, fileHash) in files.hashes {
            guard let data = blob(fileHash), BLAKE3.name(of: data) == fileHash else { return false }
            contents.append((name, data))
        }
        let draft = folder.deletingLastPathComponent().appendingPathComponent(".\(folder.lastPathComponent)-\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: draft, withIntermediateDirectories: true)
            for (name, data) in contents + [(fileName, json)] { try data.write(to: draft.appendingPathComponent(name)) }
            if FileManager.default.fileExists(atPath: folder.path) { try FileManager.default.removeItem(at: folder) }
            try FileManager.default.moveItem(at: draft, to: folder)
            return true
        } catch {
            try? FileManager.default.removeItem(at: draft)
            return false
        }
    }

    public static func isTravelled(_ folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(fileName).path)
    }

    public var blobHashes: [String] {
        Array(hashes.values)
    }
}
