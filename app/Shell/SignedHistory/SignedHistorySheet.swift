import OpenspotCore
import SwiftUI

struct SignedHistorySheet: View {
    let model: SpotsModel
    let history: SignedHistory
    @State private var showsAll = false

    var body: some View {
        StoreSheet(
            title: "Signed By",
            line: history.runs.count > 1 ? "Each chop signed a run of versions. Click one, drag, or press ↑ or ↓ to see who signed which. A handle is the signer's own word, and the key proves who signed." : "A handle is the signer's own word, and the key proves who signed."
        ) {
            ChopBarrelCard(runs: history.runs, releases: history.releases, showsAll: showsAll)
            if history.releases.count > 1 {
                Button(showsAll ? "Show Less" : "Show All") { showsAll.toggle() }
                    .buttonStyle(.link)
                    .foregroundStyle(SpotTheme.accent)
            }
        } buttons: {
            Spacer(minLength: 0)
            Button("Done") { model.closeSignedHistory() }
                .keyboardShortcut(.defaultAction)
        }
    }
}
