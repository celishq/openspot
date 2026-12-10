import OpenspotCore
import SwiftUI

struct LibraryHideDrop: View {
    let model: SpotsModel
    let size: CGSize

    var body: some View {
        LibraryCover(shown: model.library.session.showsHideDrop ? true : nil, area: model.library.dropArea(in: size)) { _ in
            let isOver = model.isOverHideDrop
            Label("Drop to Hide", systemImage: "eye.slash")
                .font(SpotType.settingsPageTitle)
                .foregroundStyle(isOver ? SpotTheme.onAccent.color : .primary)
                .padding(.horizontal, SpotTokens.pageMargin)
                .padding(.vertical, SpotTokens.libraryRowPadding)
                .background(isOver ? SpotTheme.settingsSelection : .clear, in: Capsule())
                .spotGlass(in: Capsule())
                .scaleEffect(isOver ? MotionTokens.focusedScale : 1)
                .animation(SpotMotion.press, value: isOver)
        }
    }
}
