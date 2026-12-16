import Foundation

/// A window and a frame it had.
struct Held: Equatable {
    let id: String
    let frame: CGRect
}

/// The last move of each of the last windows. It lies in the spot's data, since the spot ends between two presses.
struct LastPlaces {
    private struct Move {
        let before: Held
        let landed: CGRect
        let area: Area?
    }

    private static let limit = 20
    private let file = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "/dev/null").appendingPathComponent("moves")

    /// The frame that the window had before its last move.
    func before(_ window: Held) -> CGRect? {
        last(window)?.before.frame
    }

    /// The area that the window's last move went to, if the window still is where that move left it.
    func area(of window: Held) -> Area? {
        last(window).flatMap { Turns.same($0.landed, window.frame) ? $0.area : nil }
    }

    func keep(_ window: Held, landed: CGRect, in area: Area?) {
        let kept = (all.filter { $0.before.id != window.id } + [Move(before: window, landed: landed, area: area)]).suffix(Self.limit)
        let lines = kept.map { move in
            ([move.before.id] + [move.before.frame, move.landed].map { "\($0.minX) \($0.minY) \($0.width) \($0.height)" } + [move.area?.parts].compactMap { $0 }).joined(separator: " ") + "\n"
        }
        try? lines.joined().write(to: file, atomically: true, encoding: .utf8)
    }

    private func last(_ window: Held) -> Move? {
        all.last { $0.before.id == window.id }
    }

    private var all: [Move] {
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        return text.split(separator: "\n").compactMap { line in
            let words = line.split(separator: " ").map(String.init)
            let sides = words.dropFirst().prefix(8).compactMap { Double($0) }
            guard sides.count == 8 else { return nil }
            func frame(_ first: Int) -> CGRect { CGRect(x: sides[first], y: sides[first + 1], width: sides[first + 2], height: sides[first + 3]) }
            return Move(before: Held(id: words[0], frame: frame(0)), landed: frame(4), area: Area(parts: words.dropFirst(9).joined(separator: " ")))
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
