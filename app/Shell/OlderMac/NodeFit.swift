import SwiftUI

struct NodeFit: ViewModifier {
    let lines: Int

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            return content.modifier(NodeFontFit(lines: lines))
        }
        return content.lineLimit(lines).minimumScaleFactor(SpotType.leastValueScale)
    }
}
