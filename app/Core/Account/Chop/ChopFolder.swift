import Foundation

public struct ChopFolder: Sendable {
    static let folderName = "chop"
    static let settingsName = "chop.toml"

    public let url: URL
    var trash: @Sendable (URL) throws -> Void = AppPlaces.systemTrash

    func isFound() -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    func isOwn() -> Bool {
        isFound() && !FileManager.default.fileExists(atPath: travelList.path)
    }

    func claim() {
        try? FileManager.default.removeItem(at: travelList)
    }

    public func read() -> Chop {
        let files = ChopLayer.allCases.compactMap { layer in
            readFile(named: layer.names).map { (layer, $0) }
        }
        let text = (try? String(contentsOf: url.appendingPathComponent(Self.settingsName), encoding: .utf8)) ?? ""
        let levels = ((try? ConfigDocument(text: text))?.values ?? [:]).compactMapValues(Self.word).mapValues { [$0] }
        return Chop(files: Dictionary(uniqueKeysWithValues: files), levels: levels)
    }

    private func readFile(named names: [String]) -> ChopFile? {
        for name in names {
            if let file = ChopFile(foundAt: url.appendingPathComponent(name).path) { return file }
        }
        return nil
    }

    private var travelList: URL {
        url.appendingPathComponent(ChopFiles.fileName)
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
