import OpenspotCore
import SwiftUI

struct HubRejectButton: View {
    let model: SpotsModel
    let item: HubListItem
    @State private var isAsking = false
    @State private var reason = ""

    private var isRunning: Bool {
        item.isOfferRunning && item.verdict == .rejected
    }

    var body: some View {
        Button {
            reason = ""
            isAsking = true
        } label: {
            HubOfferLabel(title: "Reject…", isRunning: isRunning)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .disabled(item.isOfferRunning)
        .accessibilityLabel(isRunning ? StoreVerdict.rejected.actingTitle : "Reject…")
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
