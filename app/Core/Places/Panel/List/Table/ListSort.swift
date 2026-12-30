public struct ListSort: Equatable, Sendable {
    static let input = "openspot.sort"
    private static let down = "-"
    static let downArrow = "↓"

    public let text: String

    init(text: String) {
        self.text = text
    }

    init(key: String, isDown: Bool) {
        text = isDown ? Self.down + key : key
    }

    public var isDown: Bool {
        text.hasPrefix(Self.down)
    }

    public var arrow: String {
        isDown ? Self.downArrow : "↑"
    }

    public var key: String {
        isDown ? String(text.dropFirst(Self.down.count)) : text
    }
}
