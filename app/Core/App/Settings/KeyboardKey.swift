import Foundation

public struct KeyboardKey: Equatable, Identifiable, Sendable {
    public enum Use: Equatable, Sendable {
        case shortcut(String)
        case modifier(Shortcut.Modifiers)
        case none
    }

    public let id: String
    public let label: String
    public let use: Use
    public let frame: CGRect

    var name: String? {
        switch use {
        case .shortcut(let name): name
        case .modifier(let modifier): modifier.word
        case .none: nil
        }
    }

    public var modifier: Shortcut.Modifiers? {
        if case .modifier(let modifier) = use { modifier } else { nil }
    }
}
