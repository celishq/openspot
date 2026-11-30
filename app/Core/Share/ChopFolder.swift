import Foundation

public struct ChopFolder: Sendable {
    static let shapeName = "shape.svg"
    static let bodyName = "body.png"
    static let normalName = "normal.png"
    static let artNames = [normalName, "relief.png", "relief.svg"]
    static let maskName = "finish.png"
    static let settingsName = "chop.toml"
    static let deepest = 3.0

    public let url: URL

    public func read() -> Chop {
        let path = { (name: String) -> String? in
            let file = url.appendingPathComponent(name).path
            return FileManager.default.fileExists(atPath: file) ? file : nil
        }
        let text = (try? String(contentsOf: url.appendingPathComponent(Self.settingsName), encoding: .utf8)) ?? ""
        var settings: [String: String] = [:]
        for line in text.split(whereSeparator: \.isNewline) where !line.hasPrefix("#") {
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 2 { settings[parts[0]] = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"'")) }
        }
        return Chop(
            shape: path(Self.shapeName), body: path(Self.bodyName), art: Self.artNames.lazy.compactMap(path).first, symbol: settings["symbol"] ?? Chop.plainSymbol,
            relief: settings["relief"].flatMap(Chop.Relief.init(rawValue:)) ?? .raised,
            depth: settings["depth"].flatMap(Double.init).map { min(max($0, 0), Self.deepest) } ?? 1, finish: settings["finish"].flatMap(Chop.Finish.init(rawValue:)) ?? .foil,
            shine: settings["shine"].flatMap(Double.init).map { min(max($0, 0), 1) } ?? 1, mask: path(Self.maskName)
        )
    }
}
