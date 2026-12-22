import Foundation

public struct ListedTheme: Identifiable, Equatable, Sendable {
    public let name: String
    public let isBuiltIn: Bool
    public let isUsed: Bool
    public let theme: Theme
    public var surfaces: ThemeSurfaces?

    public var colours: Theme.Colours {
        theme.colours
    }

    public var layout: Theme.Layout {
        theme.layout
    }

    public var id: String {
        name
    }
}
