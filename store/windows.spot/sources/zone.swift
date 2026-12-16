import Foundation

/// A zone of the screen that the person saves: an action of the spot, its name and its area. A new one has no id yet.
/// Openspot keeps the area as the value of the action, and hands it over on each press.
struct Zone {
    var id: String?
    var name: String
    var area: Area?

    /// The zones that the spot has now, from what `openspot action list` prints.
    static func all(in list: String) -> [Zone] {
        list.components(separatedBy: "\n\n").compactMap { item in
            let lines = item.split(separator: "\n")
            func field(_ key: String) -> String? {
                lines.first { $0.hasPrefix("\(key)=") }.map { Link.plain(String($0.dropFirst(key.count + 1))) }
            }
            return field("item").map { Zone(id: $0, name: field("title") ?? "Zone", area: field("value").flatMap(Area.init(parts:))) }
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
