import SwiftUI

struct LookTileTaps: ViewModifier {
    let use: () -> Void
    let edit: (() -> Void)?

    func body(content: Content) -> some View {
        if let edit {
            content
                .gesture(TapGesture().onEnded(use))
                .simultaneousGesture(TapGesture(count: 2).onEnded(edit))
        } else {
            content.onTapGesture(perform: use)
        }
    }
}
