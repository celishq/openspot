import OpenspotCore
import SwiftUI

struct HubLiftedSlot: ViewModifier {
    let hub: HubBook
    let id: String
    let shape: SpotRoundShape

    func body(content: Content) -> some View {
        let isLifted = hub.session.lifted == id
        content
            .spotShown(!isLifted)
            .background { shape.fill(SpotTheme.ink.opacity(SpotTheme.track)).spotShown(isLifted) }
    }
}
