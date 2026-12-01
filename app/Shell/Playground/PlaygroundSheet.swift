import OpenspotCore
import SwiftUI

struct PlaygroundSheet: View {
    let output: Frame
    let title: String
    @State private var sample: (panel: SheetParts, list: ItemList)?

    var body: some View {
        ScrollView([.vertical, .horizontal]) {
            SpotSampleSheet(panel: sample?.panel, list: sample?.list ?? ItemList()) {
                SpotSheetTitle(title: output.root?.value("title") ?? title, subtitle: output.root?.value("detail"))
            }
            .padding(SpotTokens.playgroundHeaderPadding)
            .containerRelativeFrame([.horizontal, .vertical]) { length, _ in length }
        }
        .defaultScrollAnchor(.center)
        .onChange(of: output, initial: true) {
            sample = (SheetParts(output: output), SpotSheetPicture.list(of: output))
        }
    }
}
