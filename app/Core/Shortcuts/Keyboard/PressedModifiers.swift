public struct PressedModifiers: Equatable, Sendable {
    public private(set) var left: Shortcut.Modifiers
    public private(set) var right: Shortcut.Modifiers

    public init(left: Shortcut.Modifiers = [], right: Shortcut.Modifiers = []) {
        self.left = left
        self.right = right
    }

    public var layer: Shortcut.Modifiers {
        left.union(right)
    }

    public func holds(_ key: KeyboardKey) -> Bool {
        key.modifier.map { (key.isRight ? right : left).contains($0) } ?? false
    }

    mutating func toggle(_ key: KeyboardKey) {
        guard let modifier = key.modifier else { return }
        let isOn = holds(key)
        left.subtract(modifier)
        right.subtract(modifier)
        guard !isOn else { return }
        if key.isRight { right.insert(modifier) } else { left.insert(modifier) }
    }
}
