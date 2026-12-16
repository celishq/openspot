import Foundation

public struct KeyboardKey: Equatable, Identifiable, Sendable {
    public enum Kind: Equatable, Sendable {
        case shortcut(String)
        case modifier(Shortcut.Modifiers)
        case none
    }

    public let id: String
    public let label: String
    public let kind: Kind
    public let frame: CGRect

    public func trigger(in layer: Shortcut.Modifiers) -> Trigger? {
        switch kind {
        case .shortcut(let name): Shortcut(text: KeyText(modifiers: layer, name: name).text).map { .key($0) }
        case .modifier(let modifier): layer.isEmpty ? .tap(modifier) : nil
        case .none: nil
        }
    }

    var isRight: Bool {
        id.hasPrefix(Keyboard.rightSide)
    }

    public var modifier: Shortcut.Modifiers? {
        if case .modifier(let modifier) = kind { modifier } else { nil }
    }
}
