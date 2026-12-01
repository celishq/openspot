import OpenspotCore
import SwiftUI

struct PlaygroundSheet: View {
    let output: Frame
    let title: String
    @State private var sample: (panel: SheetParts, list: ItemList)?

    var body: some View {
        let list = sample?.list ?? ItemList()
        let size = SpotSheetBody.size(of: sample?.panel, list: list)
        let scale = min(1, SpotTokens.playgroundSheetRoom / size.width)
        SpotSampleSheet(panel: sample?.panel, list: list) {
            SpotSheetTitle(title: output.root?.value("title") ?? title, subtitle: output.root?.value("detail"))
        }
        .scaleEffect(scale)
        .frame(width: size.width * scale, height: size.height * scale)
        .onChange(of: output, initial: true) {
            sample = (SheetParts(output: output), SpotSheetPicture.list(of: output))
        }
    }
}
