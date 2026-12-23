/// What the sheets are made of, by its name in Settings. Each look has a file of its own beside this one.
enum Look: String, CaseIterable, Codable {
    case sticker = "Sticker", openspot = "Openspot", macos = "macOS", calendar = "Calendar"

    /// The look after this one, round and round.
    var next: Look {
        let all = Look.allCases
        return all[((all.firstIndex(of: self) ?? 0) + 1) % all.count]
    }

    /// The colors it comes in, in the order of their keys from ⌘1, its own first. Those it shares with another look have
    /// the same key there. Openspot and macOS come in none.
    var colors: [SheetColor] {
        switch self {
        case .sticker: StickerShade.all.colors
        case .openspot, .macos: []
        case .calendar: CalendarShade.all.colors
        }
    }

    /// The color it shows for the one a sheet was given, which is its own when it doesn't come in that one.
    func color(for given: SheetColor?) -> SheetColor? { given.flatMap { colors.contains($0) ? $0 : nil } ?? colors.first }

    @MainActor func style(dark: Bool, color given: SheetColor? = nil) -> Style {
        switch self {
        case .sticker: .sticker(StickerShade.all[given])
        case .openspot: .openspot(dark: dark)
        case .macos: .macos(dark: dark)
        case .calendar: .calendar(CalendarShade.all[given])
        }
    }
}
