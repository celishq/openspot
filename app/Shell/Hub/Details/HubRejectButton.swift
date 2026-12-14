import OpenspotCore
import SwiftUI

struct HubRejectButton: View {
    let model: SpotsModel
    let isDisabled: Bool
    @State private var isAsking = false
    @State private var reason = ""

    var body: some View {
        Button("Reject…") {
            reason = ""
            isAsking = true
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .disabled(isDisabled)
        .fixedSize()
        .alert("Reject this release?", isPresented: $isAsking) {
            TextField("Reason", text: $reason)
            Button("Reject", role: .destructive) { model.rejectProposal(reason: reason) }
                .disabled(reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The Store won't list it, and its author reads your reason.")
        }
    }
}
