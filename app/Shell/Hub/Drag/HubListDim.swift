import OpenspotCore
import SwiftUI

struct HubListDim: ViewModifier {
    let hub: HubBook

    func body(content: Content) -> some View {
        content.opacity(hub.session.showsHideDrop ? SpotTheme.hideDropDim : 1)
    }
}
