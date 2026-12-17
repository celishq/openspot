import Foundation

public struct ListedTheme: Identifiable, Equatable, Sendable {
    public let name: String
    public let isBuiltIn: Bool
    public let isUsed: Bool
    public let theme: Theme
    public var isDraft = false
    public var isEdited = false

    public var colours: Theme.Colours {
        theme.colours
    }

    public var layout: Theme.Layout {
        theme.layout
    }

    public var id: String {
        name
    }

    public func isWorn(by skin: Skin) -> Bool {
        skin.theme.map { $0 == name } ?? (isUsed && !isBuiltIn)
    }
}
