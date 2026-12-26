import Foundation

/// The lines of a `.gitignore`, asked only about folders.
struct Ignore {
    private struct Line {
        let parts: [String]
        let ignores: Bool
    }

    /// Whether its one line is `*`, which a tool such as `venv` writes in a folder that it made.
    let coversItsFolder: Bool
    private let lines: [Line]

    init(_ text: String) {
        let written = text.split(whereSeparator: \.isNewline).map(Self.trimmed).filter { !$0.isEmpty && !$0.hasPrefix("#") }
        coversItsFolder = written == ["*"]
        lines = written.compactMap(Self.line)
    }

    /// Whether the lines ignore a folder, by the names of the path to it, or nil when none names it. The last line that
    /// does wins.
    func answer(for names: [String]) -> Bool? {
        lines.last { Self.fits($0.parts[...], names[...]) }?.ignores
    }

    /// A line of only stars, such as `/*`, says which files a repo keeps, not what a tool made, so it counts for nothing.
    private static func line(_ text: String) -> Line? {
        let ignores = !text.hasPrefix("!")
        var pattern = ignores ? text : String(text.dropFirst())
        if pattern.hasSuffix("/") { pattern.removeLast() }
        let isPlaced = pattern.contains("/")
        let parts = pattern.split(separator: "/").map(String.init)
        guard parts.contains(where: { $0.contains { $0 != "*" } }) else { return nil }
        return Line(parts: isPlaced ? parts : ["**"] + parts, ignores: ignores)
    }

    private static func trimmed(_ line: Substring) -> String {
        var line = line
        while line.last == " " || line.last == "\t", !line.hasSuffix("\\ ") { line.removeLast() }
        return String(line)
    }

    private static func fits(_ parts: ArraySlice<String>, _ names: ArraySlice<String>) -> Bool {
        guard let part = parts.first else { return names.isEmpty }
        if part == "**" {
            if parts.count == 1 { return !names.isEmpty }
            return names.indices.contains { fits(parts.dropFirst(), names[$0...]) }
        }
        guard let name = names.first, fnmatch(part, name, FNM_CASEFOLD) == 0 else { return false }
        return fits(parts.dropFirst(), names.dropFirst())
    }
}
