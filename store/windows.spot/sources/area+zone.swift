import Foundation

extension Area {
    private static let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "/dev/null")

    /// Reads the parts of the screen that `parts` writes.
    init?(parts text: String) {
        let parts = text.split(separator: " ").compactMap { Double($0) }
        guard parts.count == 4 else { return nil }
        self.init(x: Span(start: parts[0], length: parts[2]), y: Span(start: parts[1], length: parts[3]))
    }

    /// The area as `openspot window move` reads parts of the screen: its left, its top, its width and its height.
    var parts: String {
        [x.start, y.start, x.length, y.length].map { $0 == 0 ? "0" : $0 == 1 ? "1" : "\(Double($0))" }.joined(separator: " ")
    }

    /// A short name for the area, such as `Left 1/3` or `Top Left 1/2 × 1/2`.
    var name: String {
        if x.isFull, y.isFull { return "Full Screen" }
        let sizes = [x, y].filter { !$0.isFull }.map(\.part).joined(separator: " × ")
        return [place.map { $0.capitalized }, sizes].compactMap { $0 }.joined(separator: " ")
    }

    /// Draws the area on a small screen, and gives back the path of the picture. Its name holds the area, so a zone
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
