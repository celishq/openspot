import Foundation

enum SkinFileKind: String {
    case sticker = ".stickers"
    case picture = ".pictures"

    func read(in folder: URL) -> Set<String> {
        guard let text = try? String(contentsOf: folder.appendingPathComponent(rawValue), encoding: .utf8) else { return [] }
        return Set(text.split(separator: "\n").map(String.init).filter { !$0.isEmpty })
    }

    func mark(_ file: URL) {
        let folder = file.deletingLastPathComponent()
        var names = read(in: folder)
        guard names.insert(file.lastPathComponent).inserted else { return }
        write(names, in: folder)
    }

    func unmark(_ file: URL) {
        let folder = file.deletingLastPathComponent()
        var names = read(in: folder)
        guard names.remove(file.lastPathComponent) != nil else { return }
        write(names, in: folder)
    }

    private func write(_ names: Set<String>, in folder: URL) {
        try? (names.sorted().joined(separator: "\n") + "\n").write(to: folder.appendingPathComponent(rawValue), atomically: true, encoding: .utf8)
    }
}
