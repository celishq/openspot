/// What the sheets are made of, by its name in Settings. Each look has a file of its own beside this one.
enum Look: String, CaseIterable {
    case sticker = "Sticker", openspot = "Openspot", macos = "macOS", calendar = "Calendar"

    /// Whether a sheet is the page of its day, which prints its weekday and so takes no name of the person's.
    var isPage: Bool { self == .calendar }

    @MainActor func style(dark: Bool) -> Style {
        switch self {
        case .sticker: .sticker
        case .openspot: .openspot(dark: dark)
        case .macos: .macos(dark: dark)
        case .calendar: .calendar
        }
    }
}
