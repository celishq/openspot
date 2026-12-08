import OpenspotCore
import SwiftUI

struct ManageLiftedSlot: ViewModifier {
    let manage: ManageBook
    let id: String
    let shape: SpotRoundShape

    func body(content: Content) -> some View {
        let isLifted = manage.lifted == id
        content
            .spotShown(!isLifted)
            .background { shape.fill(SpotTheme.ink.opacity(SpotTheme.track)).spotShown(isLifted) }
    }
}
