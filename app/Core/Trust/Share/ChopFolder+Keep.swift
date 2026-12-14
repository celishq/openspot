import Foundation

extension ChopFolder {
    public func keep(_ chop: Chop) throws {
        let file = url.appendingPathComponent(Self.settingsName)
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        guard var document = try? ConfigDocument(text: text) else {
            throw SpotError.fault("Openspot cannot read `\(Self.settingsName)`. Fix it, or remove it for a new one.")
        }
        for (key, value) in chop.levels { document.set(key, to: .string(value)) }
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(document.text.utf8).write(to: file, options: .atomic)
        try? FileManager.default.removeItem(at: url.appendingPathComponent(ChopFiles.fileName))
    }
}
