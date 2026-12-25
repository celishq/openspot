import OpenspotCore
import SwiftUI

struct HubRemoveButton: View {
    let model: SpotsModel
    let item: HubListItem
    let right: StoreRemovals.Right
    @State private var isAsking = false

    var body: some View {
        Button(item.act == .removing ? "Removing…" : "Remove from Store…") { isAsking = true }
            .disabled(item.act != nil)
            .fixedSize()
            .modifier(HubReasonAlert(
                title: "Remove \(item.title) from the Store?",
                message: right == .admin ? "The Store won't list it, and its author reads your reason. People who have it keep it." : "The Store won't list it. People who have it keep it.",
                act: "Remove", asksReason: right == .admin, isShown: $isAsking
            ) { model.removeFromStore(reason: $0) })
    }
}
