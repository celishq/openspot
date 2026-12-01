import OpenspotCore
import SwiftUI

struct PlaygroundSheet: View {
    let output: Frame
    let title: String
    @State private var sample: (panel: SheetParts, list: ItemList)?

    var body: some View {
        let list = sample?.list ?? ItemList()
        let size = SpotSheetBody.size(of: sample?.panel, list: list)
        let room = CGSize(width: SpotTokens.playgroundPreviewWidth - 2 * SpotTokens.padding, height: SpotTokens.playgroundPaneHeight - 2 * SpotTokens.padding)
        let scale = min(1, room.width / size.width, room.height / size.height)
        SpotSampleSheet(panel: sample?.panel, list: list) {
            SpotSheetTitle(title: output.root?.value("title") ?? title, subtitle: output.root?.value("detail"))
        }
        .scaleEffect(scale)
        .frame(width: size.width * scale, height: size.height * scale)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: output, initial: true) {
            sample = (SheetParts(output: output), SpotSheetPicture.list(of: output))
        }
    }
}
