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
    /// that changes gets a new picture. Each edge lies on half a point, so the lines stay sharp at 17 points.
    func icon() -> String {
        let marks = [x.start, y.start, x.length, y.length].map { "\(Int(($0 * 1000).rounded()))" }
        let url = Self.folder.appendingPathComponent("zone-\(marks.joined(separator: "-")).svg")
        func side(_ span: Span, from low: CGFloat, over size: CGFloat) -> (start: CGFloat, length: CGFloat) {
            let ends = [span.start, span.start + span.length].map { ($0 * size * 2).rounded() / 2 }
            let length = max(ends[1] - ends[0], 1)
            return (low + min(ends[0], size - length), length)
        }
        let across = side(x, from: 2.5, over: 12), down = side(y, from: 4.5, over: 8)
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
