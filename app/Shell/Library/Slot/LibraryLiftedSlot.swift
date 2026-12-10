import OpenspotCore
import SwiftUI

struct LibraryLiftedSlot: ViewModifier {
    let library: LibraryBook
    let id: String
    let shape: SpotRoundShape

    func body(content: Content) -> some View {
        let isLifted = library.session.lifted == id
        content
            .spotShown(!isLifted)
            .background { shape.fill(SpotTheme.ink.opacity(SpotTheme.track)).spotShown(isLifted) }
    }
}
