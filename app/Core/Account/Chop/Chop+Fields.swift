import Foundation

extension Chop {
    public init(values: [String: [String]]) {
        let files = ChopLayer.allCases.compactMap { layer in
            values[Self.key(of: layer)]?.last.map { (layer, ChopFile(path: $0, stamp: values[Self.stampKey(of: layer)]?.last ?? "")) }
        }
        self.init(files: Dictionary(uniqueKeysWithValues: files), levels: values)
    }

    init(files: [ChopLayer: ChopFile], levels values: [String: [String]]) {
        self.init(
            files: files, symbol: values["symbol"]?.last ?? Self.plainSymbol,
            relief: values["relief"]?.last.flatMap(Relief.init(rawValue:)) ?? .raised, depth: values["depth"]?.last.flatMap(Double.init) ?? 1,
            finish: values["finish"]?.last.flatMap(Finish.init(rawValue:)) ?? .foil, shine: values["shine"]?.last.flatMap(Double.init) ?? 1
        )
    }

    var fields: [(String, String)] {
        ChopLayer.allCases.flatMap { layer in
            files[layer].map { [(Self.key(of: layer), $0.path), (Self.stampKey(of: layer), $0.stamp)] } ?? []
        } + [("symbol", symbol), ("relief", relief.rawValue), ("depth", String(depth)), ("finish", finish.rawValue), ("shine", String(shine))]
    }

    var levels: [(String, String)] {
        [("relief", relief.rawValue), ("depth", Self.word(depth)), ("finish", finish.rawValue), ("shine", Self.word(shine))]
    }

    private static func key(of layer: ChopLayer) -> String {
        "\(layer.rawValue)-file"
    }

    private static func stampKey(of layer: ChopLayer) -> String {
        "\(layer.rawValue)-stamp"
    }

    private static func word(_ level: Double) -> String {
        level == level.rounded() ? String(Int(level)) : String(format: "%.2f", level)
    }
}
