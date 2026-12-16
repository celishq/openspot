import Foundation

public struct ChopFolder: Sendable {
    static let folderName = "chop"
    static let shapeName = "shape.svg"
    static let bodyName = "body.png"
    static let normalName = "normal.png"
    static let artNames = [normalName, heightName, reliefShapeName]
    static let maskName = "finish.png"
    static let settingsName = "chop.toml"

    public let url: URL
    var trash: @Sendable (URL) throws -> Void = AppPlaces.systemTrash

    func isFound() -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    public func read() -> Chop {
        let path = { (name: String) -> String? in
            let file = url.appendingPathComponent(name).path
            return FileManager.default.fileExists(atPath: file) ? file : nil
        }
        let text = (try? String(contentsOf: url.appendingPathComponent(Self.settingsName), encoding: .utf8)) ?? ""
        var values = ((try? ConfigDocument(text: text))?.values ?? [:]).compactMapValues(Self.word).mapValues { [$0] }
        for (key, file) in [("shape", path(Self.shapeName)), ("body", path(Self.bodyName)), ("art", Self.artNames.lazy.compactMap(path).first), ("mask", path(Self.maskName))] {
            values[key] = file.map { [$0] }
        }
        return Chop(values: values)
    }

    private static func word(_ value: ConfigDocument.Value) -> String? {
        switch value {
        case .string(let text): text
        case .integer(let number): String(number)
        case .number(let number): String(number)
        default: nil
        }
    }
}
