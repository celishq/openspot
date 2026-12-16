import Foundation

/// A window and a frame it had.
struct Held: Equatable {
    let id: String
    let frame: CGRect
}

/// The frame that each of the last windows had before its last move. It lies in the spot's data, since the spot ends
/// between two presses.
struct LastPlaces {
    private static let limit = 20
    private let file = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "/dev/null").appendingPathComponent("moves")

    func before(_ window: Held) -> CGRect? {
        all.last { $0.id == window.id }?.frame
    }

    func keep(_ window: Held) {
        let kept = (all.filter { $0.id != window.id } + [window]).suffix(Self.limit)
        let lines = kept.map { "\($0.id) \($0.frame.minX) \($0.frame.minY) \($0.frame.width) \($0.frame.height)\n" }
        try? lines.joined().write(to: file, atomically: true, encoding: .utf8)
    }

    private var all: [Held] {
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").compactMap { line in
            let words = line.split(separator: " ")
            let numbers = words.dropFirst().compactMap { Double($0) }
            guard numbers.count == 4 else { return nil }
            return Held(id: String(words[0]), frame: CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]))
        }
    }
}

extension CGRect {
    /// The frame as `openspot window move` reads points. It takes a number from 0 to 1 as a part of the screen, so a 0
    /// and a 1 go a hair outside.
    var words: String {
        func word(_ number: CGFloat) -> String {
            if number == 0 { return "-0.01" }
            if number == 1 { return "1.01" }
            return number == number.rounded() ? "\(Int(number))" : "\(number)"
        }
        return [word(minX), word(minY), word(width), word(height)].joined(separator: " ")
    }
}
