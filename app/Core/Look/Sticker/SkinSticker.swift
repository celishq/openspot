import CoreGraphics
import Foundation

public struct SkinSticker: Equatable, Sendable, Identifiable {
    public enum Part: String, CaseIterable, Sendable {
        case field, cards, panel
    }

    public enum Depth: String, CaseIterable, Sendable {
        case front, inside, behind
    }

    public static let table = "sticker"

    public struct Fit: Equatable, Sendable {
        public var x: Double
        public var y: Double
        public var size: Double
        public var hidden: Bool

        public init(x: Double, y: Double, size: Double, hidden: Bool = false) {
            self.x = x
            self.y = y
            self.size = size
            self.hidden = hidden
        }
    }

    public struct Place: Equatable, Sendable {
        public let x: Double
        public let isFlipped: Bool
    }

    public static let across: ClosedRange<Double> = -0.5...1.5
    public static let down: ClosedRange<Double> = -0.5...1.5
    public static let sizes: ClosedRange<Double> = 8...400
    public static let turns: ClosedRange<Double> = -180...180
    public static let middle = 0.5

    private static func turned(_ degrees: Double) -> Double {
        let left = degrees.remainder(dividingBy: 360)
        return left == -180 ? 180 : left
    }

    public let picture: URL
    public var part: Part
    public var x: Double {
        didSet { x = Self.held(x, to: Self.across) }
    }
    public var y: Double {
        didSet { y = Self.held(y, to: Self.down) }
    }
    public var size: Double {
        didSet { size = Self.held(size, to: Self.sizes) }
    }
    public var rotation: Double {
        didSet { rotation = Self.turned(rotation) }
    }
    public var opacity: Double {
        didSet { opacity = Self.held(opacity, to: 0...1) }
    }
    public var mirror: Bool
    public var depth: Depth
    public var hidden = false
    public var fits: [String: Fit] = [:]

    public var id: String { picture.lastPathComponent }

    public func on(_ card: SpotSize) -> SkinSticker {
        on(.card(card))
    }

    public func on(_ frame: LookFrame) -> SkinSticker {
        guard let fit = fits[frame.name] else { return self }
        var next = self
        next.x = fit.x
        next.y = fit.y
        next.size = fit.size
        next.hidden = hidden || fit.hidden
        return next
    }

    public func isShown(on card: SpotSize) -> Bool {
        fits[card.name]?.hidden != true
    }

    public func fitting(_ placed: SkinSticker, on card: SpotSize) -> SkinSticker {
        fitting(placed, on: .card(card))
    }

    public func fitting(_ placed: SkinSticker, on frame: LookFrame) -> SkinSticker {
        var next = self
        next.fits[frame.name] = Fit(x: placed.x, y: placed.y, size: placed.size, hidden: fits[frame.name]?.hidden ?? false)
        next.rotation = placed.rotation
        next.opacity = placed.opacity
        next.mirror = placed.mirror
        next.depth = placed.depth
        return next
    }

    public func only(on frame: LookFrame) -> SkinSticker {
        var next = fitting(self, on: frame)
        for other in LookFrame.fitted where other != frame {
            var fit = fits[other.name] ?? Fit(x: x, y: y, size: size)
            fit.hidden = true
            next.fits[other.name] = fit
        }
        return next
    }

    public func showing(_ isShown: Bool, on card: SpotSize) -> SkinSticker {
        var next = self
        var fit = fits[card.name] ?? Fit(x: x, y: y, size: size)
        fit.hidden = !isShown
        next.fits[card.name] = fit
        return next
    }

    public var places: [Place] {
        let first = Place(x: x, isFlipped: false)
        return mirror ? [first, Place(x: 1 - x, isFlipped: true)] : [first]
    }

    public func center(of place: Place, in room: CGSize) -> CGPoint {
        CGPoint(x: room.width * place.x, y: room.height * y)
    }

    public func turn(of place: Place) -> Double {
        place.isFlipped ? -rotation : rotation
    }

    public func holds(_ point: CGPoint, at place: Place, in room: CGSize) -> Bool {
        let center = center(of: place, in: room), angle = -turn(of: place) * .pi / 180
        let dx = point.x - center.x, dy = point.y - center.y
        let across = dx * cos(angle) - dy * sin(angle), down = dx * sin(angle) + dy * cos(angle)
        return abs(across) <= size / 2 && abs(down) <= size / 2
    }

    public func moved(by step: CGSize, from place: Place, in room: CGSize, reach: CGFloat? = nil) -> SkinSticker {
        guard room.width > 0, room.height > 0 else { return self }
        var next = self
        next.x = x + step.width / room.width * (place.isFlipped ? -1 : 1)
        next.y = y + step.height / room.height
        if let reach {
            next.x = min(max(next.x, -reach / room.width), 1 + reach / room.width)
            next.y = min(max(next.y, -reach / room.height), 1 + reach / room.height)
        }
        return next
    }

    public func with(picture: URL) -> SkinSticker {
        var next = SkinSticker(picture: picture, part: part, x: x, y: y, size: size, rotation: rotation, opacity: opacity, mirror: mirror, depth: depth, hidden: hidden)
        next.fits = fits
        return next
    }

    public func twisted(scale: Double, angle: Double) -> SkinSticker {
        var next = self
        next.size = size * scale
        next.rotation = rotation + angle
        return next
    }

    public init(picture: URL, part: Part = .field, x: Double = 0.5, y: Double = 0, size: Double = 64, rotation: Double = 0, opacity: Double = 1, mirror: Bool = false, depth: Depth = .front, hidden: Bool = false) {
        self.picture = picture
        self.hidden = hidden
        self.rotation = Self.turned(rotation)
        self.opacity = Self.held(opacity, to: 0...1)
        self.mirror = mirror
        self.depth = depth
        self.part = part
        self.x = Self.held(x, to: Self.across)
        self.y = Self.held(y, to: Self.down)
        self.size = Self.held(size, to: Self.sizes)
    }

    init(table: ConfigDocument.Table, in folder: URL) throws {
        guard case .string(let file)? = table["picture"], !file.isEmpty, !file.contains("/"), !file.hasPrefix(".") else {
            throw SpotError.fault("\(Skin.file): a sticker names a picture of its folder, such as picture = \"eyes.gif\".")
        }
        let part: Part
        switch table["part"] {
        case nil: part = .field
        case .string(let word)?:
            guard let known = Part(rawValue: word) else { throw SpotError.fault("\(Skin.file): the part of a sticker is field, cards or panel.") }
            part = known
        default: throw SpotError.fault("\(Skin.file): the part of a sticker is field, cards or panel.")
        }
        self.init(picture: folder.appendingPathComponent(file), part: part, x: Self.number(table["x"]) ?? 0.5, y: Self.number(table["y"]) ?? 0, size: Self.number(table["size"]) ?? 64, rotation: Self.number(table["rotation"]) ?? 0, opacity: Self.number(table["opacity"]) ?? 1, mirror: try Self.flag(table["mirror"], named: "mirror"), depth: try Self.depth(of: table), hidden: try Self.flag(table["hidden"], named: "hidden"))
        for frame in LookFrame.fitted {
            switch table[frame.name] {
            case nil: continue
            case .table(let pairs)?:
                let fit = Fit(x: Self.held(Self.number(pairs["x"]) ?? x, to: Self.across), y: Self.held(Self.number(pairs["y"]) ?? y, to: Self.down), size: Self.held(Self.number(pairs["size"]) ?? size, to: Self.sizes), hidden: try Self.flag(pairs["hidden"], named: "hidden"))
                fits[frame.name] = fit
            default: throw SpotError.fault("\(Skin.file): \(frame.name) of a sticker is a table of x, y, size and hidden, such as { x = 0.5, y = 0, size = 40 }.")
            }
        }
    }

    var table: ConfigDocument.Table {
        ConfigDocument.Table(Self.table, [
            ("picture", .string(picture.lastPathComponent)), ("part", .string(part.rawValue)),
            ("x", .number((x * 1000).rounded() / 1000)), ("y", .number((y * 1000).rounded() / 1000)), ("size", .number(size.rounded()))
        ] + (rotation != 0 ? [("rotation", .number(rotation.rounded()))] : []) + (opacity < 1 ? [("opacity", .number((opacity * 100).rounded() / 100))] : [])
          + (mirror ? [("mirror", .boolean(true))] : []) + (depth == .front ? [] : [("depth", .string(depth.rawValue))]) + (hidden ? [("hidden", .boolean(true))] : [])
          + LookFrame.fitted.compactMap { frame in fits[frame.name].map { (frame.name, Self.value(of: $0)) } })
    }

    private static func value(of fit: Fit) -> ConfigDocument.Value {
        var pairs: [String: ConfigDocument.Value] = ["x": .number((fit.x * 1000).rounded() / 1000), "y": .number((fit.y * 1000).rounded() / 1000), "size": .number(fit.size.rounded())]
        if fit.hidden { pairs["hidden"] = .boolean(true) }
        return .table(pairs)
    }

    private static func number(_ value: ConfigDocument.Value?) -> Double? {
        switch value {
        case .number(let number)?: number
        case .integer(let number)?: Double(number)
        default: nil
        }
    }

    private static func depth(of table: ConfigDocument.Table) throws -> Depth {
        switch table["depth"] {
        case .string(let word)?:
            guard let depth = Depth(rawValue: word) else { throw SpotError.fault("\(Skin.file): the depth of a sticker is front, inside or behind.") }
            return depth
        case nil: return try flag(table["behind"], named: "behind") ? .behind : .front
        default: throw SpotError.fault("\(Skin.file): the depth of a sticker is front, inside or behind.")
        }
    }

    private static func flag(_ value: ConfigDocument.Value?, named name: String) throws -> Bool {
        switch value {
        case nil: false
        case .boolean(let flag)?: flag
        default: throw SpotError.fault("\(Skin.file): \(name) of a sticker is true or false.")
        }
    }

    private static func held(_ value: Double, to range: ClosedRange<Double>) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
