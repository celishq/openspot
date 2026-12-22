import Foundation

public struct Theme: Equatable, Sendable {
    private var choices = ThemeValues()
    private var exact = ThemeValues()
    public private(set) var colours = Colours()
    public private(set) var layout = Layout()
    public private(set) var faults: [String] = []

    public static var keys: [ThemeKey] {
        choiceKinds.map(\.key)
    }

    static let lookColours = ["background", "ink", "accent", "highlight", "good", "warn", "bad"]

    static let choiceKinds: [(key: ThemeKey, kind: ThemeKind)] = ["dark", "light"].flatMap { section in
        lookColours.map { (ThemeKey(section: section, key: $0), ThemeKind.colour) }
    } + Self.lookKinds.map { (ThemeKey(section: "look", key: $0.0), $0.1) }

    private static let lookKinds: [(String, ThemeKind)] = [
        ("glass", .words(Glass.allCases.map(\.rawValue))), ("backdrop", .words(Backdrop.Style.allCases.map(\.rawValue))),
        ("reach", .words(Backdrop.Reach.allCases.map(\.rawValue))), ("corner", .points()), ("density", .factor), ("type", .points()), ("speed", .factor)
    ]

    static let exactKinds: [(key: ThemeKey, kind: ThemeKind)] = ["dark", "light"].flatMap { section in
        Appearance.exactKinds.map { (ThemeKey(section: section, key: $0.0), $0.1) }
    } + Layout.exactKinds.map { (ThemeKey(section: "advanced", key: $0.0), $0.1) }

    public init() {}

    public func choice(_ key: ThemeKey) -> ConfigDocument.Value? {
        choices[key] ?? exact[key]
    }

    public static func kind(of key: ThemeKey) -> ThemeKind? {
        (choiceKinds + exactKinds).first { $0.key == key }?.kind
    }

    public static func value(of text: String, for key: ThemeKey) throws -> ConfigDocument.Value {
        guard let kind = kind(of: key) else {
            throw SpotError.failed(1, "\(key.section).\(key.key) is not a key of a theme. Run `openspot help theme` to see each one.")
        }
        let value: ConfigDocument.Value = switch kind {
        case .colour, .words: .string(text)
        default: Int(text).map { .integer($0) } ?? Double(text).map { .number($0) } ?? .string(text)
        }
        guard kind.accepts(value) else { throw SpotError.failed(1, "\(key.section).\(key.key) is \(kind.meaning).") }
        return value
    }

    public func setting(_ key: ThemeKey, to value: ConfigDocument.Value) -> Theme {
        var next = self
        if Self.exactKinds.contains(where: { $0.key == key }) { next.exact[key] = value } else { next.choices[key] = value }
        next.colours = Colours(choices: next.choices, exact: next.exact)
        next.layout = Layout(choices: next.choices, exact: next.exact)
        return next
    }

    public init(unreadable fault: String, over base: Theme = Theme()) {
        self = base
        faults.append(fault)
    }

    public init(text: String, over base: Theme = Theme()) {
        self = base
        let document: ConfigDocument
        do {
            document = try ConfigDocument(text: text)
        } catch {
            faults.append("theme.toml: \((error as? SpotError)?.reason ?? String(describing: error))")
            return
        }
        for key in document.values.keys.sorted() {
            faults.append("theme.toml: \(key) is not a key of a theme.")
        }
        let choiceKinds = Dictionary(uniqueKeysWithValues: Self.choiceKinds.map { ($0.key, $0.kind) })
        let exactKinds = Dictionary(uniqueKeysWithValues: Self.exactKinds.map { ($0.key, $0.kind) })
        var own = ThemeValues()
        var exact = ThemeValues()
        for section in document.sections where section.name != ThemeLevel.surfaceSection {
            for key in section.keys {
                let id = ThemeKey(section: section.name, key: key)
                guard let kind = choiceKinds[id] ?? exactKinds[id] else {
                    faults.append("theme.toml: \(id.name) is not a key of a theme.")
                    continue
                }
                guard kind.accepts(section[key]) else {
                    faults.append("theme.toml: \(id.name) is \(kind.meaning).")
                    continue
                }
                if choiceKinds[id] != nil { own[id] = section[key] } else { exact[id] = section[key] }
            }
        }
        choices = choices.merging(own)
        self.exact = exact
        colours = Colours(choices: choices, exact: exact)
        layout = Layout(choices: choices, exact: exact)
    }
}
