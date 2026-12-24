import OpenspotCore
import SwiftUI

struct HubRemoveButton: View {
    let model: SpotsModel
    let item: HubListItem
    let reach: StoreRemovals.Reach
    @State private var isAsking = false
    @State private var reason = ""

    var body: some View {
        Button(item.act == .removing ? "Removing…" : "Remove from Store…") {
            reason = ""
            isAsking = true
        }
        .disabled(item.act != nil)
        .fixedSize()
        .alert("Remove \(item.title) from the Store?", isPresented: $isAsking) {
            if reach == .admin { TextField("Reason", text: $reason) }
            Button("Remove", role: .destructive) { model.removeFromStore(reason: reason) }
                .disabled(reach == .admin && reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(reach == .admin ? "The Store won't list it, and its author reads your reason. People who have it keep it." : "The Store won't list it. People who have it keep it.")
        }
    }
}
