/// The colors a look comes in, each with its own shade of it, in the order of their keys from ⌘1. The first is the one of
/// the look.
struct Shades<Shade> {
    let all: KeyValuePairs<SheetColor, Shade>

    var colors: [SheetColor] { all.map(\.key) }

    /// The shade for the color a sheet was given, or the one of the look when it doesn't come in that color.
    subscript(given: SheetColor?) -> Shade { (all.first { $0.key == given } ?? all[0]).value }
}
