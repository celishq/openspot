import Foundation

extension Area {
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
}
