import OpenspotCore
import SwiftUI

struct PlaygroundSheet: View {
    let output: Frame
    let title: String
    @State private var sample: (panel: SheetParts, list: ItemList)?
    @State private var selected = 0

    var body: some View {
        let list = sample?.list ?? ItemList()
        let size = SpotSheetBody.size(of: sample?.panel, list: list)
        let scale = min(1, SpotTokens.playgroundSheetRoom / size.width)
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            SpotSheetTitle(title: output.root?.value("title") ?? title, subtitle: output.root?.value("detail"))
            SpotSheetBody(panel: sample?.panel, list: list, onPick: pick(in: list), onPoint: pick(in: list), selection: { [selected] in selected })
        }
        .padding(SpotTokens.padding)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: SpotRoundShape(radius: SpotTokens.cardRadius))
        .modifier(SpotGlass())
        .environment(\.spotIsShown, true)
        .scaleEffect(scale)
        .frame(width: size.width * scale, height: size.height * scale)
        .onChange(of: output, initial: true) {
            sample = (SheetParts(output: output), SpotSheetPicture.list(of: output))
        }
    }

    private func pick(in list: ItemList) -> (SpotItem) -> Void {
        { item in selected = list.shown.firstIndex { $0 == item } ?? selected }
    }
}
