import OpenspotCore
import SwiftUI

struct SpotSheetBody: View {
    let panel: SheetParts?
    let host: any NodeHost & ItemsHost
    var search: String?
    var room = SpotTokens.listRoom
    var size: CGSize?

    var body: some View {
        if let panel, panel.holdsParts {
            if let search, panel.top.hasField { SpotSheetSearchRow(word: host.list.prompt ?? SearchPrompt.word(for: search)) }
            SheetPartsView(panel: panel, host: host, size: size)
        } else {
            SpotItemsView(host: host, room: room, width: size?.width)
        }
    }
}
