import Foundation

/// A window and a frame it had.
struct Held: Equatable {
    let id: String
    let frame: CGRect
}

/// The moves of windows: the one under way, the ones that wait, and the last one of each of the last windows. The last
/// ones lie in the spot's data, since the spot ends between two presses.
final class WindowMoves {
    private struct Move {
        let before: Held
        let landed: CGRect
        let area: Area?
    }

    private static let limit = 20
    private let file = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? "/dev/null").appendingPathComponent("moves")
    private let queue = DispatchQueue(label: "moves")
    private var underway: [String: Area] = [:]

    /// Moves the front window after the moves before it, so a fast second press waits for the first. It keeps the frame
    /// that the window had and the one it got, then hands over what `openspot` answered.
    func start(_ window: Held?, to frame: String, in area: Area? = nil, done: @escaping (_ status: Int32, _ text: String) -> Void) {
        if let window { underway[window.id] = area }
        queue.async {
            let before = Self.now(window)
            let answer = openspot(["window", "move", frame])
            let landed = Self.now(window)
            let text = String(decoding: answer.output + answer.errors, as: UTF8.self)
            DispatchQueue.main.async { [self] in
                if let window, underway[window.id] == area { underway[window.id] = nil }
                if answer.status == 0, let before, let landed { keep(before, landed: landed.frame, in: area) }
                done(answer.status, text)
            }
        }
    }

    /// The frame that the window had before its last move.
    func before(_ window: Held) -> CGRect? {
        last(window)?.before.frame
    }

    /// The area that the window is on its way to, or that its last move went to if it still is where that move left it.
    func area(of window: Held) -> Area? {
        underway[window.id] ?? last(window).flatMap { Turns.same($0.landed, window.frame) ? $0.area : nil }
    }

    /// The window with the frame it has now, or as it was read when another window is in front.
    private static func now(_ window: Held?) -> Held? {
        guard let front = Front.read().window, front.id == window?.id else { return window }
        return front
    }

    private func keep(_ window: Held, landed: CGRect, in area: Area?) {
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
