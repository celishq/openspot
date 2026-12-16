import Foundation

/// A zone of the screen that the person saves: an action of the spot, its name and its area. A new one has no id yet.
/// Openspot keeps the area as the value of the action, and hands it over on each press.
struct Zone {
    var id: String?
    var name: String
    var block: Block?

    /// The zones that the spot has now, from what `openspot action list` prints.
    static func all(in list: String) -> [Zone] {
        list.components(separatedBy: "\n\n").compactMap { item in
            let lines = item.split(separator: "\n")
            func field(_ key: String) -> String? {
                lines.first { $0.hasPrefix("\(key)=") }.map { Link.plain(String($0.dropFirst(key.count + 1))) }
            }
            return field("item").map { Zone(id: $0, name: field("title") ?? "Zone", block: field("value").flatMap(Block.init(parts:))) }
        }
    }

    /// The id of the zone, or a new one cut from its name, such as `zone-left-1-3`, that none of these zones has.
    func id(among zones: [Zone]) -> String {
        if let id { return id }
        let words = name.lowercased().split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.joined(separator: "-")
        let base = words.isEmpty ? "zone-1" : "zone-\(words)"
        let taken = Set(zones.compactMap(\.id))
        return ([base] + (2...taken.count + 2).map { "\(base)-\($0)" }).first { !taken.contains($0) } ?? base
    }
}

extension Block {
    private static let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "/dev/null")

    /// Reads the parts of the screen that `parts` writes.
    init?(parts text: String) {
        let parts = text.split(separator: " ").compactMap { Double($0) }
        guard parts.count == 4 else { return nil }
        self.init(x: Span(start: parts[0], length: parts[2]), y: Span(start: parts[1], length: parts[3]))
    }

    /// The block as `openspot window move` reads parts of the screen: its left, its top, its width and its height.
    var parts: String {
        [x.start, y.start, x.length, y.length].map { $0 == 0 ? "0" : $0 == 1 ? "1" : "\(Double($0))" }.joined(separator: " ")
    }

    /// A short name for the block, such as `Left 1/3` or `Top Left 1/2 × 1/2`.
    var name: String {
        if x.isFull, y.isFull { return "Full Screen" }
        let sizes = [x, y].filter { !$0.isFull }.map(\.part).joined(separator: " × ")
        return [place.map { $0.capitalized }, sizes].compactMap { $0 }.joined(separator: " ")
    }

    /// Draws the block on a small screen, and gives back the path of the picture. Its name holds the block, so a zone
    /// that changes gets a new picture.
    func icon() -> String {
        let marks = [x.start, y.start, x.length, y.length].map { "\(Int(($0 * 1000).rounded()))" }
        let url = Self.folder.appendingPathComponent("zone-\(marks.joined(separator: "-")).svg")
        let zone = [4 + x.start * 16, 6 + y.start * 12, x.length * 16, y.length * 12].map { String(format: "%.2f", $0) }
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">
        <rect x="1.9" y="3.9" width="20.2" height="16.2" rx="3.6" fill="none" stroke="#8E8E93" stroke-width="1.8"/>
        <rect x="\(zone[0])" y="\(zone[1])" width="\(zone[2])" height="\(zone[3])" rx="1.6" fill="#8E8E93"/>
        </svg>
        """
        try? svg.write(to: url, atomically: true, encoding: .utf8)
        return url.path
    }
}
