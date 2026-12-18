import Foundation

public struct Skin: Equatable, Sendable {
    public enum Material: String, CaseIterable, Sendable {
        case flat, soft, hard, liquid
    }

    public enum Lay: String, CaseIterable, Sendable {
        case pieces, cards, panel
    }

    public enum Number: String, CaseIterable, Sendable {
        case x, y, zoom, colour, dim
        case fluffiness, density, shape, touch
        case chips, depth, light
        case waviness, thickness, ripples, flow
        case openX = "open-x", openY = "open-y", openZoom = "open-zoom"

        public var range: ClosedRange<Double> {
            switch self {
            case .x, .y, .dim, .shape, .touch, .openX, .openY: 0...1
            case .zoom: 0.5...5
            case .openZoom: 1...5
            case .colour, .thickness, .flow: 0...2
            case .fluffiness: 2...14
            case .density: 0.5...1.8
            case .chips, .waviness: 0...10
            case .depth: 0...3
            case .light, .ripples: 0...1.8
            }
        }

        public var standard: Double {
            switch self {
            case .x, .y, .openX, .openY: 0.5
            case .zoom, .colour, .density, .shape, .depth, .thickness, .flow, .openZoom: 1
            case .dim: 0.75
            case .fluffiness: 8
            case .touch: 0.1
            case .chips, .waviness: 4
            case .light, .ripples: 0.9
            }
        }
    }

    public static let file = "skin.toml"
    public static let lookFile = "look.toml"
    public static let kind = "skin"
    public static let lookKind = "look"
    public static let looksSection = "looks"

    public static func file(in folder: URL) -> String {
        folder.pathExtension == lookKind ? lookFile : file
    }

    public var name: String { Self.name(of: folder) }

    public static func name(of folder: URL) -> String {
        folder.deletingPathExtension().lastPathComponent
    }

    public var isLook: Bool { folder.pathExtension == Self.lookKind }

    public private(set) var picture: URL?
    public private(set) var folder: URL
    public var material: Material
    public var lay: Lay
    private var numbers: [Number: Double]
    public var stickers: [SkinSticker] = []
    public var colours = SkinColours()
    public func stack(of parts: Set<SkinSticker.Part>, hasSurface: Bool) -> [SkinLayer] {
        let ids = { (depth: SkinSticker.Depth) in self.stickers.filter { $0.depth == depth && parts.contains($0.part) }.map { SkinLayer.sticker($0.id) } }
        guard hasSurface else { return ids(.behind) + ids(.inside) + ids(.front) }
        return ids(.behind) + [.picture] + ids(.inside) + ids(.front)
    }

    public mutating func restack(_ bottomFirst: [SkinLayer]) {
        let picture = bottomFirst.firstIndex(of: .picture)
        var left = stickers
        var moved: [SkinSticker] = []
        for (index, layer) in bottomFirst.enumerated() {
            guard case .sticker(let id) = layer, let found = left.firstIndex(where: { $0.id == id }) else { continue }
            var sticker = left.remove(at: found)
            if let picture {
                sticker.depth = index < picture ? .behind : sticker.depth == .behind ? .inside : sticker.depth
            }
            moved.append(sticker)
        }
        stickers = left + moved
    }

    public mutating func move(_ layer: SkinLayer, to target: Int, in bottomFirst: [SkinLayer]) {
        var order = bottomFirst
        guard let from = order.firstIndex(of: layer) else { return }
        order.remove(at: from)
        order.insert(layer, at: min(max(target, 0), order.count))
        restack(order)
    }

    public func moved(to place: URL) -> Skin {
        var next = self
        next.folder = place
        next.picture = picture.map { place.appendingPathComponent($0.lastPathComponent) }
        next.stickers = stickers.map { $0.with(picture: place.appendingPathComponent($0.picture.lastPathComponent)) }
        return next
    }

    public func look(in place: URL, picture copy: URL?) -> Skin {
        var next = Skin(stickersIn: place)
        next.picture = copy
        next.isBare = isBare
        next.material = material
        next.lay = .cards
        next.numbers = numbers
        next.colours = colours
        return next
    }

    public func lying(on base: Skin) -> Skin {
        guard picture == nil, !isBare, base.picture != nil else { return self }
        var next = base
        next.folder = folder
        next.stickers = stickers
        next.saved = saved
        next.cardLook = cardLook
        next.cardLooks = cardLooks
        return next
    }

    public mutating func put(_ sticker: SkinSticker) {
        guard let index = stickers.firstIndex(where: { $0.id == sticker.id }) else { return }
        stickers[index] = sticker
    }

    public mutating func remove(sticker id: String) {
        stickers.removeAll { $0.id == id }
    }

    public func sticker(at point: CGPoint, on part: SkinSticker.Part, in room: CGSize) -> (sticker: SkinSticker, place: SkinSticker.Place)? {
        let shown = stickers.filter { $0.part == part && !$0.hidden }
        for sticker in SkinSticker.Depth.allCases.flatMap({ depth in shown.filter { $0.depth == depth }.reversed() }) {
            if let place = sticker.places.reversed().first(where: { sticker.holds(point, at: $0, in: room) }) { return (sticker, place) }
        }
        return nil
    }
    public var saved = false
    public var isBare = false
    public var cardLook: String?
    public var theme: String?
    public var cardLooks: [String: CardLookChoice] = [:]

    public func cardLook(of spot: String) -> CardLookChoice? {
        if let own = cardLooks[spot] { return own }
        if let whole = LookTarget(spot).spot, whole != spot, let own = cardLooks[whole] { return own }
        return cardLook.map { .worn($0) }
    }


    public var onSheet: Skin {
        guard lay == .cards else { return self }
        var skin = self
        skin[.zoom] = self[.openZoom]
        skin[.x] = self[.openX]
        skin[.y] = self[.openY]
        return skin
    }

    public var withOpenPart: Skin {
        var skin = self
        skin[.x] = self[.openX]
        skin[.y] = self[.openY]
        skin[.zoom] = self[.openZoom]
        return skin
    }

    public mutating func takeOpenPart(of edited: Skin) {
        self[.openX] = edited[.x]
        self[.openY] = edited[.y]
        self[.openZoom] = edited[.zoom]
    }

    public var onOneCard: Skin {
        var skin = self
        skin.lay = .cards
        return skin
    }

    public subscript(number: Number) -> Double {
        get { numbers[number] ?? number.standard }
        set { numbers[number] = Self.held(newValue, to: number) }
    }

    public init(picture: URL, guess: SkinGuess) {
        self.picture = picture
        folder = picture.deletingLastPathComponent()
        material = guess.material
        lay = guess.lay
        numbers = [:]
        take(guess)
    }

    public init(stickersIn folder: URL) {
        picture = nil
        self.folder = folder
        material = .flat
        lay = .panel
        numbers = [:]
    }

    public mutating func wear(_ next: URL?, guess: SkinGuess?) {
        let isFirst = picture == nil
        isBare = next == nil
        picture = next
        guard isFirst, let guess else { return }
        material = guess.material
        lay = guess.lay
        take(guess)
    }

    public mutating func take(_ guess: SkinGuess) {
        numbers = [.shape: guess.shape, .touch: guess.touch]
    }

    public func write() throws {
        let file = folder.appendingPathComponent(Self.file(in: folder))
        var document = (try? String(contentsOf: file, encoding: .utf8)).flatMap { try? ConfigDocument(text: $0) } ?? ConfigDocument()
        if let picture { document.set("picture", to: .string(picture.lastPathComponent)) } else { document.remove("picture") }
        document.set("material", to: .string(material.rawValue))
        document.set("lay", to: .string(lay.rawValue))
        for number in Number.allCases {
            if let value = numbers[number] { document.set(number.rawValue, to: .number((value * 1000).rounded() / 1000)) } else { document.remove(number.rawValue) }
        }
        if saved { document.set("saved", to: .boolean(true)) } else { document.remove("saved") }
        if isBare { document.set("bare", to: .boolean(true)) } else { document.remove("bare") }
        document.remove("spot")
        if let cardLook { document.set("look", to: .string(cardLook)) } else { document.remove("look") }
        if let theme { document.set("theme", to: .string(theme)) } else { document.remove("theme") }
        var table = ConfigDocument.Table(Self.looksSection)
        for id in cardLooks.keys.sorted() {
            let key = id.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" } ? id : "\"\(id)\""
            switch cardLooks[id] {
            case .worn(let name)?: table[key] = .string(name)
            case .plain?: table[key] = .boolean(false)
            case nil: break
            }
        }
        document.sections.removeAll { $0.name == Self.looksSection }
        if !cardLooks.isEmpty { document.sections.append(table) }
        colours.write(into: &document)
        document.tables.removeAll { $0.name == SkinSticker.table }
        document.tables += stickers.map(\.table)
        try document.text.write(to: file, atomically: true, encoding: .utf8)
    }

    public init(folder: URL) throws {
        let name = folder.lastPathComponent
        let file = Self.file(in: folder)
        guard let text = try? String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8) else {
            throw SpotError.fault("The folder \(name) has no \(file).")
        }
        let document: ConfigDocument
        do { document = try ConfigDocument(text: text) } catch { throw Self.fault((error as? SpotError)?.reason ?? String(describing: error)) }
        let known = ["picture", "material", "lay", "saved", "bare", "spot", "look", "theme", Self.looksSection, SkinSticker.table] + SkinColours.sections + Number.allCases.map(\.rawValue)
        if let key = (document.keys + document.sections.map(\.name) + document.tables.map(\.name)).first(where: { !known.contains($0) }) {
            throw Self.fault("\(key) is not a key of a skin.")
        }
        self.folder = folder
        if let value = document.values["picture"] {
            guard case .string(let file) = value, !file.isEmpty, !file.contains("/"), !file.hasPrefix(".") else {
                throw Self.fault("picture is the name of a file of its folder, such as \"fur.png\".")
            }
            let picture = folder.appendingPathComponent(file)
            let kind = try? FileManager.default.attributesOfItem(atPath: picture.path)[.type] as? FileAttributeType
            guard kind == .typeRegular else { throw SpotError.fault("The folder \(name) has no \(file).") }
            self.picture = picture
        } else {
            picture = nil
        }
        material = try Self.word(document.values["material"], or: .flat, fault: "material is flat, soft, hard or liquid.")
        lay = try Self.word(document.values["lay"], or: .panel, fault: "lay is pieces, cards or panel.")
        var numbers: [Number: Double] = [:]
        for number in Number.allCases {
            switch document.values[number.rawValue] {
            case nil: break
            case .number(let value)?: numbers[number] = Self.held(value, to: number)
            case .integer(let value)?: numbers[number] = Self.held(Double(value), to: number)
            default: throw Self.fault("\(number.rawValue) is a number from \(Self.text(number.range.lowerBound)) to \(Self.text(number.range.upperBound)).")
            }
        }
        self.numbers = numbers
        switch document.values["saved"] {
        case nil: saved = false
        case .boolean(let flag)?: saved = flag
        default: throw Self.fault("saved is true or false.")
        }
        switch document.values["bare"] {
        case nil: isBare = false
        case .boolean(let flag)?: isBare = flag && picture == nil
        default: throw Self.fault("bare is true or false.")
        }
        switch document.values["look"] {
        case nil: cardLook = nil
        case .string(let word)? where Self.holds(word): cardLook = word
        default: throw Self.fault("look is the name of a look of the looks folder, such as \"Fur\".")
        }
        switch document.values["theme"] {
        case nil: theme = nil
        case .string(let word)? where !word.isEmpty: theme = word
        default: throw Self.fault("theme is the name of a theme, such as \"Dracula\".")
        }
        for table in document.sections where table.name == Self.looksSection {
            for key in table.keys {
                let id = Manifest.path(key).joined(separator: ".")
                switch table[key] {
                case .string(let word)? where Self.holds(word): cardLooks[id] = .worn(word)
                case .boolean(false)?: cardLooks[id] = .plain
                default: throw Self.fault("the look of \(id) is the name of a look, or false for none.")
                }
            }
        }
        do { colours = try SkinColours(document: document) } catch { throw Self.fault((error as? SpotError)?.reason ?? String(describing: error)) }
        stickers = try document.tables(named: SkinSticker.table).map { try SkinSticker(table: $0, in: folder) }
        if let twice = Dictionary(grouping: stickers, by: \.id).first(where: { $0.value.count > 1 })?.key {
            throw Self.fault("two stickers name \(twice). Give each sticker a picture of its own.")
        }
    }

    public static func holds(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains { $0 == "/" || $0 == ":" || $0.isNewline }
    }

    private static func held(_ value: Double, to number: Number) -> Double {
        min(max(value, number.range.lowerBound), number.range.upperBound)
    }

    private static func word<Word: RawRepresentable<String>>(_ value: ConfigDocument.Value?, or standard: Word, fault: String) throws -> Word {
        guard let value else { return standard }
        guard case .string(let text) = value, let word = Word(rawValue: text) else { throw Self.fault(fault) }
        return word
    }

    private static func text(_ number: Double) -> String {
        number == number.rounded() ? String(Int(number)) : String(number)
    }

    private static func fault(_ words: String) -> SpotError {
        SpotError.fault("\(file): \(words)")
    }
}
