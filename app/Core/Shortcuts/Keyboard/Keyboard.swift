import Foundation

public struct Keyboard: Equatable, Sendable {
    public static let mac = Keyboard()
    static let rightSide = "right-"

    public let keys: [KeyboardKey]
    public let size: CGSize

    private init() {
        let letters = { (text: String) in text.map { (id: String($0), width: CGFloat(1)) } }
        let rows: [[(id: String, width: CGFloat)]] = [
            letters("`1234567890-=") + [("backspace", 1.5)],
            [("tab", 1.5)] + letters("qwertyuiop[]\\"),
            [("capslock", 1.75)] + letters("asdfghjkl;'") + [("return", 1.75)],
            [("shift", 2.25)] + letters("zxcvbnm,./") + [("right-shift", 2.25)],
            [("fn", 1), ("ctrl", 1), ("option", 1), ("cmd", 1.25), ("space", 5), ("right-cmd", 1.25), ("right-option", 1), ("left", 1), ("up", 1), ("right", 1)]
        ]
        var keys: [KeyboardKey] = []
        for (line, row) in rows.enumerated() {
            var x: CGFloat = 0
            for key in row {
                let half = key.id == "up"
                keys.append(Self.key(key.id, frame: CGRect(x: x, y: CGFloat(line), width: key.width, height: half ? 0.5 : 1)))
                if half { keys.append(Self.key("down", frame: CGRect(x: x, y: CGFloat(line) + 0.5, width: key.width, height: 0.5))) }
                x += key.width
            }
        }
        self.keys = keys
        size = CGSize(width: keys.map(\.frame.maxX).max() ?? 0, height: CGFloat(rows.count))
    }

    private static func key(_ id: String, frame: CGRect) -> KeyboardKey {
        if let modifier = Shortcut.Modifiers(word: id.replacingOccurrences(of: rightSide, with: "")) {
            return KeyboardKey(id: id, label: modifier.marks, kind: .modifier(modifier), frame: frame)
        }
        let label = switch id {
        case "capslock": "⇪"
        case "fn": id
        default: KeyText(modifiers: [], name: id).keyLabel
        }
        let isUsed = Shortcut(text: "option+\(id)") != nil
        return KeyboardKey(id: id, label: label, kind: isUsed ? .shortcut(id) : .none, frame: frame)
    }

    public func key(at point: CGPoint) -> KeyboardKey? {
        keys.first { $0.frame.contains(point) }
    }

    public func key(_ id: String) -> KeyboardKey? {
        keys.first { $0.id == id }
    }
}
