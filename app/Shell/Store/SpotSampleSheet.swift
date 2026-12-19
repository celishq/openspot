import OpenspotCore
import SwiftUI

struct SpotSampleSheet<Header: View>: View {
    let sheet: StillSheet
    var search: String?
    @ViewBuilder let header: Header
    @State private var selected = 0

    var body: some View {
        let size = sheet.size
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            header
            SpotSheetBody(panel: sheet.panel, list: sheet.list, search: search, onPick: pick, onPoint: pick, selection: { [selected] in selected })
        }
        .padding(SpotTokens.padding)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: SpotRoundShape(radius: SpotTokens.cardRadius))
        .modifier(SpotGlass())
        .environment(\.spotIsShown, true)
    }

    private func pick(_ item: SpotItem) {
        selected = sheet.list.shown.firstIndex { $0 == item } ?? selected
    }
}
