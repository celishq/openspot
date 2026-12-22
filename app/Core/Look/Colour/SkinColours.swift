import Foundation

public struct SkinColours: Equatable, Sendable {
    public static let sections = ["light", "dark"]

    public private(set) var light: [LookColourRole: ThemeColor] = [:]
    public private(set) var dark: [LookColourRole: ThemeColor] = [:]

    public init() {}

    public var isEmpty: Bool {
        light.isEmpty && dark.isEmpty
    }

    public func colour(_ role: LookColourRole, isDark: Bool) -> ThemeColor? {
        isDark ? dark[role] : light[role]
    }

    public mutating func set(_ role: LookColourRole, isDark: Bool, to colour: ThemeColor?) {
        if isDark { dark[role] = colour } else { light[role] = colour }
    }

    func over(_ base: SkinColours) -> SkinColours {
        var next = base
        next.light.merge(light) { $1 }
        next.dark.merge(dark) { $1 }
        return next
    }

    func differing(from base: SkinColours) -> SkinColours {
        var next = self
        next.light = light.filter { base.light[$0.key] != $0.value }
        next.dark = dark.filter { base.dark[$0.key] != $0.value }
        return next
    }

    init(document: ConfigDocument) throws {
        for table in document.sections where Self.sections.contains(table.name) {
            for key in table.keys {
                guard let role = LookColourRole(rawValue: key) else { throw SpotError.fault("\(key) is not a colour of a spot in a theme. A spot has text, selection and background.") }
                guard case .string(let text)? = table[key], let colour = ThemeColor(text: text) else { throw SpotError.fault("\(table.name).\(key) is a colour, such as \"#1E66F5\".") }
                set(role, isDark: table.name == "dark", to: colour)
            }
        }
    }

    func write(into document: inout ConfigDocument) {
        document.sections.removeAll { Self.sections.contains($0.name) }
        for (name, colours) in [("light", light), ("dark", dark)] where !colours.isEmpty {
            var table = ConfigDocument.Table(name)
            for role in LookColourRole.allCases {
                if let colour = colours[role] { table[role.rawValue] = .string(colour.text) }
            }
            document.sections.append(table)
        }
    }
}
