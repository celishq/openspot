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

        func held(_ value: Double) -> Double {
            min(max(value, range.lowerBound), range.upperBound)
        }
    }

    public private(set) var level: String?
    public private(set) var picture: URL?
    public private(set) var folder: URL
    public var material: Material
    public var lay: Lay
    private(set) var numbers: [Number: Double]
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

    func moved(to folder: URL, place: (URL) -> URL) -> Skin {
        var next = self
        next.folder = folder
        next.picture = picture.map(place)
        next.stickers = stickers.map { $0.with(picture: place($0.picture)) }
        return next
    }

    func with(level: String) -> Skin {
        var next = self
        next.level = level
        return next
    }

    public func isSame(as other: Skin) -> Bool {
        folder == other.folder && level == other.level
    }

    var isPlain: Bool {
        picture == nil && material == .flat && stickers.isEmpty
    }

    var onCards: Skin {
        var next = onOneCard
        next.stickers = stickers.filter { $0.part == .cards }
        next.isBare = false
        return next
    }

    var withoutSurface: Skin {
        var next = Skin(in: folder)
        next.level = level
        next.lay = level == nil ? .panel : .cards
        next.stickers = stickers
        next.colours = colours
        return next
    }

    mutating func put(_ picture: URL?, isBare: Bool) {
        self.picture = picture
        self.isBare = isBare
    }

    public func lying(on base: Skin) -> Skin {
        guard picture == nil, !isBare, base.picture != nil else { return self }
        var next = base
        next.folder = folder
        next.level = level
        next.stickers = stickers
        next.colours = colours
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

    public private(set) var isBare = false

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
        set { numbers[number] = number.held(newValue) }
    }

    public init(in folder: URL) {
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
        refine(guess)
    }

    mutating func refine(_ guess: SkinGuess) {
        material = guess.material
        if level == nil { lay = guess.lay }
        take(guess)
    }

    public mutating func take(_ guess: SkinGuess) {
        numbers = [.shape: guess.shape, .touch: guess.touch]
    }
}
