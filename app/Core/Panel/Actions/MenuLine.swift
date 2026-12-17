import CoreGraphics

public enum MenuLine: Hashable, Sendable {
    case search
    case title(String, above: Int)
    case divider(above: Int)
    case row(Int)
    case miss(String)

    var advance: CGFloat {
        if case .divider = self { SpotTokens.menuDividerRoom } else { SpotTokens.menuRow + SpotTokens.menuRowGap }
    }
}
