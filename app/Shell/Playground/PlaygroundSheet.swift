import OpenspotCore
import SwiftUI

struct PlaygroundSheet: View {
    let output: Frame
    let title: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.spotDrawsGlass) private var drawsGlass
    @State private var look: ColorScheme?
    @State private var sample: (panel: SheetParts, list: ItemList)?

    private static let seed = "playground"

    var body: some View {
        let list = sample?.list ?? ItemList()
        ZStack {
            if drawsGlass {
                SpotWallpaper(seed: Self.seed)
                sheet(list: list)
            } else {
                SpotPictureStage(size: SpotSheetBody.size(of: sample?.panel, list: list), radius: SpotTokens.cardRadius, seed: Self.seed) { sheet(list: list) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, look ?? scheme)
        .overlay(alignment: .topTrailing) {
            Picker("Look", selection: Binding(get: { look ?? scheme }, set: { look = $0 })) {
                Text("Dark").tag(ColorScheme.dark)
                Text("Light").tag(ColorScheme.light)
            }
            .spotPickerStyle(segmented: true)
            .labelsHidden()
            .fixedSize()
            .padding(SpotTokens.padding)
        }
        .onChange(of: output, initial: true) {
            sample = (SheetParts(output: output), SpotSheetPicture.list(of: output))
        }
    }

    private func sheet(list: ItemList) -> some View {
        SpotSampleSheet(panel: sample?.panel, list: list) {
            SpotSheetTitle(title: output.root?.value("title") ?? title, subtitle: output.root?.value("detail"))
        }
    }
}
