import Foundation

/// A zone of the screen that the person saves: its action, its name and its block. A new one has no id yet.
struct Zone {
    var id: String?
    var name: String
    var block: Block?
}

/// The block of each zone, by the id of its action. Openspot keeps the name, the icon and the shortcut of an action, and
/// this keeps where it places a window.
struct Zones {
    /// The zones of `spot.toml`, until the person changes one.
    private static let first = [
        "full": Block(x: .full, y: .full),
        "center": Block(x: Span(start: 0.175, length: 0.65), y: Span(start: 0.175, length: 0.65)),
        "left": Block(x: Span(start: 0, length: 1 / 2), y: .full),
        "right": Block(x: Span(start: 1 / 2, length: 1 / 2), y: .full),
        "top": Block(x: .full, y: Span(start: 0, length: 1 / 2)),
        "bottom": Block(x: .full, y: Span(start: 1 / 2, length: 1 / 2)),
    ]
    private let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "/dev/null")
    private var file: URL { folder.appendingPathComponent("zones") }

    func block(of id: String) -> Block? {
        kept[id] ?? Self.first[id]
    }

    func keep(_ block: Block, as id: String) {
        var all = kept
        all[id] = block
        let lines = all.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value.parts)\n" }
        try? lines.joined().write(to: file, atomically: true, encoding: .utf8)
    }

    /// An id for a new zone, cut from its name, such as `left-third`, that no zone has.
    func id(for name: String) -> String {
        let words = name.lowercased().split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.joined(separator: "-")
        let base = words.isEmpty ? "zone" : "zone-\(words)"
        return ([base] + (2...).lazy.prefix(1000).map { "\(base)-\($0)" }).first { block(of: $0) == nil } ?? base
    }

    /// Draws the zone on a small screen, and gives back the path of the picture. Its name holds the area, so a zone that
    /// changes gets a new picture.
    func icon(of block: Block) -> String {
        let parts = [block.x.start, block.y.start, block.x.length, block.y.length].map { Int(($0 * 1000).rounded()) }
        let url = folder.appendingPathComponent("zone-\(parts.map(String.init).joined(separator: "-")).svg")
        let zone = [4 + block.x.start * 16, 6 + block.y.start * 12, block.x.length * 16, block.y.length * 12].map { String(format: "%.2f", $0) }
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">
        <rect x="1.9" y="3.9" width="20.2" height="16.2" rx="3.6" fill="none" stroke="#8E8E93" stroke-width="1.8"/>
        <rect x="\(zone[0])" y="\(zone[1])" width="\(zone[2])" height="\(zone[3])" rx="1.6" fill="#8E8E93"/>
        </svg>
        """
        try? svg.write(to: url, atomically: true, encoding: .utf8)
        return url.path
    }

    private var kept: [String: Block] {
        let lines = ((try? String(contentsOf: file, encoding: .utf8)) ?? "").split(separator: "\n").map { $0.split(separator: " ").map(String.init) }
        return Dictionary(lines.compactMap { words in
            let parts = words.dropFirst().compactMap { Double($0) }
            guard parts.count == 4 else { return nil }
            return (words[0], Block(x: Span(start: parts[0], length: parts[2]), y: Span(start: parts[1], length: parts[3])))
        }) { $1 }
    }
}

extension Block {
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
}
