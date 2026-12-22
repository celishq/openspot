import SwiftUI

struct LookHover: ViewModifier {
    @State private var isOver = false

    func body(content: Content) -> some View {
        content
            .overlay { Circle().fill(Color.primary.opacity(isOver ? SpotTheme.hover : 0)).allowsHitTesting(false) }
            .onHover { isIn in withAnimation(SpotMotion.press) { isOver = isIn } }
    }
}
