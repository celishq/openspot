import OpenspotCore
import SwiftUI

struct LibrarySigners: View {
    let model: SpotsModel
    @State private var showsAll = false

    var body: some View {
        if let page = model.signersPage {
            StoreSheet(
                title: "Signed By",
                line: page.runs.count > 1 ? "Each chop signed a run of versions. Click one, drag, or press ↑ or ↓ to see who signed which. A handle is the signer's own word, and the key proves who signed." : "A handle is the signer's own word, and the key proves who signed."
            ) {
                ChopBarrelCard(runs: page.runs, releases: page.releases, showsAll: showsAll)
                    .id(page.id)
                if page.releases.count > 1 {
                    Button(showsAll ? "Show Less" : "Show All") { showsAll.toggle() }
                        .buttonStyle(.link)
                        .foregroundStyle(SpotTheme.accent)
                }
            } buttons: {
                Spacer(minLength: 0)
                Button("Done") { model.closeSigners() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}
