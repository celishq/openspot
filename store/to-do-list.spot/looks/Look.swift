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

    /// Only a sticker takes a color.
    @MainActor func style(dark: Bool, color: StickerColor = .yellow) -> Style {
        switch self {
        case .sticker: .sticker(color)
        case .openspot: .openspot(dark: dark)
        case .macos: .macos(dark: dark)
        case .calendar: .calendar
        }
    }
}
