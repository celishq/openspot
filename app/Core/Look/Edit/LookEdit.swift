import Foundation

public struct LookEdit: Equatable, Sendable {
    public enum Measure: String, CaseIterable, Identifiable, Sendable {
        case corner, density, type, speed

        public var id: Self {
            self
        }

        public var title: String {
            switch self {
            case .corner: "Corners"
            case .density: "Spacing"
            case .type: "Text Size"
            case .speed: "Motion Speed"
            }
        }

        public var range: ClosedRange<Double> {
            switch self {
            case .corner: 0...40
            case .density: 0.5...1.5
            case .type: 11...17
            case .speed: 0.5...2
            }
        }

        public var step: Double {
            switch self {
            case .corner, .type: 1
            case .density, .speed: 0.05
            }
        }

        public func words(_ value: Double) -> String {
            switch self {
            case .corner, .type: "\(Int(value.rounded())) pt"
            case .density, .speed: "\(Int((value * 100).rounded()))%"
            }
        }

        var key: ThemeKey {
            ThemeKey(section: "look", key: rawValue)
        }

        func value(_ number: Double) -> ConfigDocument.Value {
            switch self {
            case .corner, .type: .integer(Int(number.rounded()))
            case .density, .speed: .number(((number / step).rounded() * step * 100).rounded() / 100)
            }
        }
    }

    public static let newName = "New Look"
    public static let hues = 12
    public static let shades = 5

    public static var swatches: [String] {
        let grays = (0..<hues).map { step -> String in
            let level = Double(step) / Double(hues - 1)
            return HexColor(red: level, green: level, blue: level).text
        }
        let colours = (0..<shades).flatMap { shade in
            (0..<hues).map { hue in
                Self.colour(hue: Double(hue) / Double(hues), lightness: 0.25 + 0.5 * Double(shade + 1) / Double(shades + 1)).text
            }
        }
        return grays + colours
    }

    private static func colour(hue: Double, lightness: Double) -> HexColor {
        let chroma = (1 - abs(2 * lightness - 1)) * 0.85
        let part = { (shift: Double) -> Double in
            let k = (shift + hue * 12).truncatingRemainder(dividingBy: 12)
            return lightness - chroma / 2 * max(-1, min(k - 3, 9 - k, 1))
        }
        return HexColor(red: part(0), green: part(8), blue: part(4))
    }

    public let name: String
    public var title: String
    public let isMade: Bool
    public let before: String?
    public let entry: Theme
    public private(set) var theme: Theme
    public private(set) var changed: [ThemeKey: ConfigDocument.Value] = [:]

    public init(name: String, theme: Theme, isMade: Bool = false, before: String? = nil) {
        self.name = name
        title = name
        self.isMade = isMade
        self.before = before
        entry = theme
        self.theme = theme
    }

    public func colour(_ role: LookColourRole, isDark: Bool) -> ThemeColor {
        role.colour(in: isDark ? theme.colours.dark : theme.colours.light)
    }

    public func value(_ measure: Measure) -> Double {
        switch theme.choice(measure.key) {
        case .integer(let number): Double(number)
        case .number(let number): number
        default: measure == .corner ? theme.layout.radius.card : 1
        }
    }

    public mutating func set(_ role: LookColourRole, isDark: Bool, hex: String) {
        for key in role.keys {
            let text = key == "glass-tint" ? ThemeColor(text: hex).map(LookColourRole.cardBackground)?.text ?? hex : hex
            set(ThemeKey(section: isDark ? "dark" : "light", key: key), .string(text))
        }
    }

    public mutating func set(_ measure: Measure, to number: Double) {
        let clamped = min(max(number, measure.range.lowerBound), measure.range.upperBound)
        set(measure.key, measure.value(clamped))
    }

    public var words: [String] {
        Self.words(of: changed)
    }

    public var pending: LookStash.Pending {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return LookStash.Pending(words: words, title: title.isEmpty || title == name ? nil : title)
    }

    public mutating func resume(_ pending: LookStash.Pending) {
        if let values = try? ThemeCall.values(of: pending.words) {
            for (key, value) in values { set(key, value) }
        }
        if let title = pending.title { self.title = title }
    }

    public var hasChanges: Bool {
        theme != entry || title != name
    }

    public mutating func keep(_ written: [ThemeKey: ConfigDocument.Value]) {
        for (key, value) in written where changed[key] == value { changed[key] = nil }
    }

    public var listed: ListedTheme {
        ListedTheme(name: name, isBuiltIn: false, isUsed: true, theme: theme)
    }

    private mutating func set(_ key: ThemeKey, _ value: ConfigDocument.Value) {
        guard theme.choice(key) != value else { return }
        theme = theme.setting(key, to: value)
        changed[key] = value
    }

    static func words(of values: [ThemeKey: ConfigDocument.Value]) -> [String] {
        values.sorted { $0.key.name < $1.key.name }.flatMap { change -> [String] in
            let value = switch change.value {
            case .string(let text): text
            case .integer(let number): String(number)
            case .number(let number): String(number)
            default: change.value.text
            }
            return ["\(change.key.section).\(change.key.key)", value]
        }
    }
}
