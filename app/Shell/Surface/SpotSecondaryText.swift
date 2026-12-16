import SwiftUI

struct SpotSecondaryText: ViewModifier {
    var ink: SpotColor?
    @Environment(\.spotIsOnSolid) private var isOnSolid

    func body(content: Content) -> some View {
        content.foregroundStyle(ink.map { AnyShapeStyle($0) } ?? (isOnSolid ? AnyShapeStyle(SpotTheme.onSolid.opacity(SpotTheme.secondary)) : AnyShapeStyle(SpotTheme.glassSecondary)))
    }
}
