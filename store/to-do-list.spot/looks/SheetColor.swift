/// The color of a sheet. Each look has its own shade of it, and a sheet keeps its color from look to look.
enum SheetColor: String, CaseIterable, Codable {
    case yellow, orange, red, blue, green, pink, purple, graphite

    var name: String { rawValue.capitalized }
}
