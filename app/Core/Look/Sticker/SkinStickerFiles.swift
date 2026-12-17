import Foundation

enum SkinStickerFiles {
    static let name = ".stickers"

    static func read(in folder: URL) -> Set<String> {
        guard let text = try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8) else { return [] }
        return Set(text.split(separator: "\n").map(String.init).filter { !$0.isEmpty })
    }

    static func mark(_ file: URL) {
        let folder = file.deletingLastPathComponent()
        var names = read(in: folder)
        guard names.insert(file.lastPathComponent).inserted else { return }
        try? (names.sorted().joined(separator: "\n") + "\n").write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
}
