import Foundation

extension ThemeLevel {
    init(theme document: ConfigDocument, in pictures: URL) throws {
        try self.init(surface: document, in: pictures, takesLay: true)
    }

    init(spot document: ConfigDocument, in pictures: URL) throws {
        let known = [Self.stickersKey, Self.surfaceSection] + SkinColours.sections
        if let key = (document.keys + document.sections.map(\.name)).first(where: { !known.contains($0) }) {
            throw SpotError.fault("\(key) is not a key of a spot in a theme.")
        }
        try self.init(surface: document, in: pictures, takesLay: false)
        colours = try SkinColours(document: document)
        switch document.values[Self.stickersKey] {
        case nil: break
        case .boolean(false)? where stickers == nil: stickers = []
        default: throw SpotError.fault("stickers is false for none, or left out.")
        }
    }

    private init(surface document: ConfigDocument, in pictures: URL, takesLay: Bool) throws {
        if let table = document.tables.first(where: { $0.name != SkinSticker.table }) {
            throw SpotError.fault("\(table.name) is not a table of a theme. A theme has [[\(SkinSticker.table)]].")
        }
        if let surface = document.sections.first(where: { $0.name == Self.surfaceSection }) {
            try read(surface, in: pictures, takesLay: takesLay)
        }
        let placed = try document.tables.map { try SkinSticker(table: $0, in: pictures) }
        if let twice = Dictionary(grouping: placed, by: \.id).first(where: { $0.value.count > 1 })?.key {
            throw SpotError.fault("two stickers name \(twice). Give each sticker a picture of its own.")
        }
        if !placed.isEmpty { stickers = placed }
    }

    private mutating func read(_ surface: ConfigDocument.Table, in pictures: URL, takesLay: Bool) throws {
        let known = ["picture", "material", "bare"] + (takesLay ? ["lay"] : []) + Skin.Number.allCases.map(\.rawValue)
        if let key = surface.keys.first(where: { !known.contains($0) }) { throw SpotError.fault("surface.\(key) is not a key of a theme.") }
        if let value = surface["picture"] {
            guard case .string(let name) = value, !name.isEmpty, !name.contains("/"), !name.hasPrefix(".") else {
                throw SpotError.fault("surface.picture is the name of a file of the theme's pictures folder, such as \"fur.png\".")
            }
            let file = pictures.appendingPathComponent(name)
            let kind = try? FileManager.default.attributesOfItem(atPath: file.path)[.type] as? FileAttributeType
            guard kind == .typeRegular else { throw SpotError.fault("the theme has no picture \(name) in its pictures folder.") }
            picture = file
        }
        switch surface["bare"] {
        case nil: break
        case .boolean(let flag)?: isBare = flag && picture == nil
        default: throw SpotError.fault("surface.bare is true or false.")
        }
        material = try Self.word(surface["material"], fault: "surface.material is flat, soft, hard or liquid.")
        lay = try Self.word(surface["lay"], fault: "surface.lay is pieces, cards or panel.")
        for number in Skin.Number.allCases {
            switch surface[number.rawValue] {
            case nil: break
            case .number(let value)?: numbers[number] = number.held(value)
            case .integer(let value)?: numbers[number] = number.held(Double(value))
            default: throw SpotError.fault("surface.\(number.rawValue) is a number from \(Self.text(number.range.lowerBound)) to \(Self.text(number.range.upperBound)).")
            }
        }
    }

    func write(theme document: inout ConfigDocument) {
        write(surface: &document)
    }

    var spotDocument: ConfigDocument {
        var document = ConfigDocument()
        if stickers?.isEmpty == true { document.set(Self.stickersKey, to: .boolean(false)) }
        colours.write(into: &document)
        write(surface: &document)
        return document
    }

    private func write(surface document: inout ConfigDocument) {
        var table = ConfigDocument.Table(Self.surfaceSection)
        table["picture"] = picture.map { .string($0.lastPathComponent) }
        if isBare { table["bare"] = .boolean(true) }
        table["material"] = material.map { .string($0.rawValue) }
        table["lay"] = lay.map { .string($0.rawValue) }
        for number in Skin.Number.allCases {
            table[number.rawValue] = numbers[number].map { .number(($0 * 1000).rounded() / 1000) }
        }
        let place = document.sections.firstIndex { $0.name == Self.surfaceSection }
        switch (place, table.keys.isEmpty) {
        case (let place?, false): document.sections[place] = table
        case (let place?, true): document.sections.remove(at: place)
        case (nil, false): document.sections.append(table)
        case (nil, true): break
        }
        document.tables = (stickers ?? []).map(\.table)
    }

    private static func word<Word: RawRepresentable<String>>(_ value: ConfigDocument.Value?, fault: String) throws -> Word? {
        guard let value else { return nil }
        guard case .string(let text) = value, let word = Word(rawValue: text) else { throw SpotError.fault(fault) }
        return word
    }

    private static func text(_ number: Double) -> String {
        number == number.rounded() ? String(Int(number)) : String(number)
    }
}
