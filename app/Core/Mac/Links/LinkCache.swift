import CryptoKit
import Foundation

struct LinkCache: Sendable {
    static let byteLimit = 64 << 20

    let folder: URL
    var limit = byteLimit

    func answer(for url: URL) -> TextBlock? {
        guard let text = try? String(contentsOf: file(of: url, kind: "page"), encoding: .utf8) else { return nil }
        return block(TextBlock.blocks(in: text).first?.fields ?? [], of: url)
    }

    func hint(for url: URL) -> TextBlock {
        block([.init(key: "url", value: url.absoluteString)], of: url)
    }

    func hasIcon(of url: URL) -> Bool {
        FileManager.default.fileExists(atPath: iconFile(of: url).path)
    }

    func keep(_ page: LinkPage, of url: URL) throws -> TextBlock {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let icon = page.icon, !icon.isEmpty { try icon.write(to: iconFile(of: url), options: .atomic) }
        if let image = page.image, !image.isEmpty { try image.write(to: file(of: url, kind: "png"), options: .atomic) }
        let fields = [TextBlock.Field(key: "url", value: page.url)] + (page.title.map { [.init(key: "title", value: $0)] } ?? [])
        try TextBlock(fields: fields).text.write(to: file(of: url, kind: "page"), atomically: true, encoding: .utf8)
        prune()
        return block(fields, of: url)
    }

    private func block(_ fields: [TextBlock.Field], of url: URL) -> TextBlock {
        let pictures = [("icon", iconFile(of: url)), ("image", file(of: url, kind: "png"))]
        let found = pictures.filter { FileManager.default.fileExists(atPath: $0.1.path) }.map { TextBlock.Field(key: $0.0, value: $0.1.path) }
        return TextBlock(fields: fields + found)
    }

    private func iconFile(of url: URL) -> URL {
        folder.appendingPathComponent("\(url.host()?.lowercased() ?? "").icon.png")
    }

    private func file(of url: URL, kind: String) -> URL {
        let hash = SHA256.hash(data: Data(url.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
        return folder.appendingPathComponent("\(hash).\(kind)")
    }

    private func prune() {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? [])
            .compactMap { file in (try? file.resourceValues(forKeys: keys)).map { (file, $0.fileSize ?? 0, $0.contentModificationDate ?? .distantPast) } }
            .sorted { $0.2 < $1.2 }
        var total = files.reduce(0) { $0 + $1.1 }
        for (file, size, _) in files where total > limit {
            try? FileManager.default.removeItem(at: file)
            total -= size
        }
    }
}
