import Foundation

public enum LookColourRole: String, CaseIterable, Identifiable, Sendable {
    case text, selection, background

    public var id: Self {
        self
    }

    public var title: String {
        switch self {
        case .text: "Text"
        case .selection: "Selection"
        case .background: "Card"
        }
    }

    var keys: [String] {
        switch self {
        case .text: ["ink", "highlight"]
        case .selection: ["accent"]
        case .background: ["background", "glass-tint"]
        }
    }

    public func colour(in appearance: Theme.Appearance) -> ThemeColor {
        switch self {
        case .text: appearance.ink
        case .selection: appearance.accent
        case .background: appearance.background
        }
    }

    public func cardColour(_ colour: ThemeColor) -> ThemeColor {
        self == .background ? Self.cardBackground(colour) : colour
    }

    public static func cardBackground(_ colour: ThemeColor) -> ThemeColor {
        colour.with(alpha: SpotTokens.lookCardTint)
    }
}
