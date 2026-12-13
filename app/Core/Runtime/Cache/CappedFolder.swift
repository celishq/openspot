import CryptoKit
import Foundation

struct CappedFolder: Sendable {
    let url: URL
    let limit: Int

    func file(named name: String) -> URL {
        url.appendingPathComponent(name)
    }

    func file(of address: String, kind: String) -> URL {
        let hash = SHA256.hash(data: Data(address.utf8)).map { String(format: "%02x", $0) }.joined()
        return file(named: kind.isEmpty ? hash : "\(hash).\(kind)")
    }

    func has(_ file: URL) -> Bool {
        FileManager.default.fileExists(atPath: file.path)
    }

    func write(_ data: Data, to file: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        prune(keeping: file)
    }

    private func prune(keeping kept: URL) {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
        let files = ((try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: Array(keys))) ?? [])
            .compactMap { file in (try? file.resourceValues(forKeys: keys)).map { (file, $0.fileSize ?? 0, $0.contentModificationDate ?? .distantPast) } }
            .sorted { $0.2 < $1.2 }
        var total = files.reduce(0) { $0 + $1.1 }
        for (file, size, _) in files where total > limit && file.standardizedFileURL != kept.standardizedFileURL {
            try? FileManager.default.removeItem(at: file)
            total -= size
        }
    }
}
