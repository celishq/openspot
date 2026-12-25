import OpenspotCore
import SwiftUI

struct HubRejectButton: View {
    let model: SpotsModel
    let item: HubListItem
    @State private var isAsking = false

    private var isRunning: Bool {
        item.act == .judging(.rejected)
    }

    var body: some View {
        Button {
            isAsking = true
        } label: {
            HubOfferLabel(title: "Reject…", isRunning: isRunning)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .disabled(item.act != nil)
        .accessibilityLabel(isRunning ? StoreVerdict.rejected.actingTitle : "Reject…")
        .fixedSize()
        .modifier(HubReasonAlert(
            title: "Reject this release?", message: "The Store won't list it, and its author reads your reason.",
            act: "Reject", isShown: $isAsking
        ) { model.rejectProposal(reason: $0) })
    }
}
