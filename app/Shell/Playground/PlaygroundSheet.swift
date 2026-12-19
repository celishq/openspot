import OpenspotCore
import SwiftUI

struct PlaygroundSheet: View {
    let output: Frame
    let title: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.spotMaterial) private var material
    @State private var look: ColorScheme?
    @State private var sample: (panel: SheetParts, list: ItemList)?

    private static let seed = "playground"

    var body: some View {
        let list = sample?.list ?? ItemList()
        ZStack {
            if material == .glass {
                SpotWallpaper(seed: Self.seed)
                sheet(list: list)
            } else {
                SpotPictureStage(size: SpotSheetBody.size(of: sample?.panel, list: list), radius: SpotTokens.cardRadius, seed: Self.seed) { sheet(list: list) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, look ?? scheme)
        .overlay(alignment: .topTrailing) {
            SpotSegments("Look", selection: Binding(get: { look ?? scheme }, set: { look = $0 }), options: [("Dark", ColorScheme.dark), ("Light", ColorScheme.light)])
                .padding(SpotTokens.padding)
        }
        .onChange(of: output, initial: true) {
            let list = SpotSheetPicture.list(of: output)
            var panel = SheetParts(output: output)
            panel.fit(list)
            sample = (panel, list)
        }
    }

    private func sheet(list: ItemList) -> some View {
        SpotSampleSheet(panel: sample?.panel, list: list) {
            SpotSheetTitle(title: output.root?.value("title") ?? title, subtitle: output.root?.value("detail"))
        }
    }
}
