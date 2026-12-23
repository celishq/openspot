/// What the sheets are made of, by its name in Settings. Each look has a file of its own beside this one.
enum Look: String, CaseIterable, Codable {
    case sticker = "Sticker", openspot = "Openspot", macos = "macOS", calendar = "Calendar"

    /// Whether a sheet is the page of its day, which prints its weekday and so takes no name of the person's.
    var isPage: Bool { self == .calendar }

    /// The look after this one, round and round.
    var next: Look {
        let all = Look.allCases
        return all[((all.firstIndex(of: self) ?? 0) + 1) % all.count]
    }

    /// The colors it comes in, in the order of their keys from ⌘1, its own first. Those it shares with another look have
    /// the same key there. The glass of Openspot comes in none.
    var colors: [SheetColor] {
        switch self {
        case .sticker: [.yellow, .blue, .green, .pink, .purple]
        case .openspot: []
        case .macos: [.orange, .blue, .green, .pink, .purple, .graphite]
        case .calendar: [.red, .blue, .green, .pink, .purple, .graphite]
        }
    }

    /// The color it shows for the one a sheet was given, which is its own when it doesn't come in that one.
    func color(for given: SheetColor?) -> SheetColor? { given.flatMap { colors.contains($0) ? $0 : nil } ?? colors.first }

    @MainActor func style(dark: Bool, color given: SheetColor? = nil) -> Style {
        let color = color(for: given) ?? .graphite
        return switch self {
        case .sticker: .sticker(color)
        case .openspot: .openspot(dark: dark)
        case .macos: .macos(dark: dark, color)
        case .calendar: .calendar(color)
        }
    }
}
