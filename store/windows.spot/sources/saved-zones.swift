import Foundation

/// The zones that the person saved. Openspot keeps each as an action of the spot, with the name that the person gives it
/// in Settings, its area as the value and a picture of the area.
enum SavedZones {
    private static let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "/dev/null")

    static func read() -> [Zone] {
        String(decoding: openspot(["action", "list"]).output, as: UTF8.self).components(separatedBy: "\n\n").compactMap { item in
            let lines = item.split(separator: "\n")
            func field(_ key: String) -> String? {
                lines.first { $0.hasPrefix("\(key)=") }.map { Link.plain(String($0.dropFirst(key.count + 1))) }
            }
            return field("item").map { Zone(id: $0, name: field("title") ?? "Zone", area: field("value").flatMap(Area.init(parts:))) }
        }
    }

    /// Keeps the area of a zone, and gives back why it could not. A new zone gets an action with its name, and then
    /// Openspot records its shortcut.
    static func keep(_ zone: Zone) -> String? {
        guard let area = zone.area else { return nil }
        let id = zone.id ?? newID(of: zone.name)
        let action = ["action", "add", id, "--value", area.parts, "--icon", icon(of: area)]
        let steps = zone.id == nil ? [action + ["--title", zone.name], ["setting", "change", "key.\(id)"]] : [action]
        for words in steps {
            let done = openspot(words)
            guard done.status != 0 else { continue }
            return String(decoding: done.errors, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? "Openspot cannot save the zone."
        }
        return nil
    }

    /// An id cut from a name, such as `zone-left-1-3`, that no zone has.
    private static func newID(of name: String) -> String {
        let words = name.lowercased().split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.joined(separator: "-")
        let base = words.isEmpty ? "zone-1" : "zone-\(words)"
        let taken = Set(read().compactMap(\.id))
        return ([base] + (2...taken.count + 2).map { "\(base)-\($0)" }).first { !taken.contains($0) } ?? base
    }

    /// Draws the area on a small screen, and gives back the path of the picture. Its name holds the area, so a zone
    /// that changes gets a new picture. Each edge lies on half a point, so the lines stay sharp at 17 points.
    private static func icon(of area: Area) -> String {
        let marks = [area.x.start, area.y.start, area.x.length, area.y.length].map { "\(Int(($0 * 1000).rounded()))" }
        let url = folder.appendingPathComponent("zone-\(marks.joined(separator: "-")).svg")
        func side(_ span: Span, from low: CGFloat, over size: CGFloat) -> (start: CGFloat, length: CGFloat) {
            let ends = [span.start, span.start + span.length].map { ($0 * size * 2).rounded() / 2 }
            let length = max(ends[1] - ends[0], 1)
            return (low + min(ends[0], size - length), length)
        }
        let across = side(area.x, from: 2.5, over: 12), down = side(area.y, from: 4.5, over: 8)
        let svg = """
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 17 17" width="17" height="17">
        <rect x="0.75" y="2.75" width="15.5" height="11.5" rx="1.75" fill="none" stroke="#8E8E93" stroke-width="1.5"/>
        <rect x="\(across.start)" y="\(down.start)" width="\(across.length)" height="\(down.length)" rx="0.5" fill="#8E8E93"/>
        </svg>
        """
        try? svg.write(to: url, atomically: true, encoding: .utf8)
        return url.path
    }
}
