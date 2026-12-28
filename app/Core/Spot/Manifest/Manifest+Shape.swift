import Foundation

extension Manifest {
    enum Shape: Equatable {
        case text
        case texts
        case number
        case flag(example: Bool)
        case word(of: [String])
        case version
        case frame
        case folders
        case sizes
        case uses

        func fault(of value: ConfigDocument.Value?, as key: String) -> String? {
            switch (self, value) {
            case (.flag, .boolean): nil
            case (.flag(let example), _): "\(key) takes true or false, such as \(key) = \(example)."
            case (.word(let words), .string(let word)) where !words.contains(word):
                "\(key) takes \(words.map { "\"\($0)\"" }.joined(separator: " or ")), such as \(key) = \"\(words.last ?? "")\"."
            case (.version, .string(let text)) where MacVersion(text) != nil: nil
            case (.version, _): "\(key) takes a version of macOS, such as \(key) = \"\(Manifest.macOSOfUndeclaredCode)\"."
            case (.frame, .string(let text)) where Manifest.frame(of: text) != nil: nil
            case (.frame, _): "\(key) takes a width and a height in points, such as \(key) = \"640x480\"."
            default: nil
            }
        }
    }

    static let shapes: [String: Shape] = [
        protocolKey: .number, macOSKey: .version, mainKey: .text, "build": .text, "test": .text, "id": .texts,
        "title": .texts, "icon": .texts, "detail": .texts, "keywords": .texts, sizeKey: .sizes,
        "edits": .texts, "starts": .texts, "views": .texts, usesKey: .uses, "places": .texts, filesKey: .folders,
        stayKey: .flag(example: true), enabledKey: .flag(example: false), menuBarKey: .flag(example: true), sheetKey: .flag(example: false),
        floatAtKey: .word(of: floatPlaces), floatSizeKey: .frame
    ]

    static func frame(of text: String) -> CGSize? {
        let sides = text.split(separator: "x", omittingEmptySubsequences: false).map { Int($0) }
        guard sides.count == 2, let width = sides[0], let height = sides[1], (100...9999).contains(width), (100...9999).contains(height) else { return nil }
        return CGSize(width: width, height: height)
    }
}
