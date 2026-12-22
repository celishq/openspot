/// What the sheets are made of, by its name in Settings.
enum Look: String, CaseIterable {
    case sticker = "Sticker", openspot = "Openspot", macos = "macOS", calendar = "Calendar"

    /// Whether it is paper, which stays light when the Mac is dark.
    var isPaper: Bool { self == .sticker || self == .calendar }
}
