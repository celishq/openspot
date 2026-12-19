import OpenspotCore
import SwiftUI

struct PlaygroundSheet: View {
    let output: Frame
    let title: String
    @Environment(\.colorScheme) private var scheme
    @Environment(\.spotMaterial) private var material
    @State private var look: ColorScheme?
    @State private var sample: StillSheet?

    private static let seed = "playground"

    var body: some View {
        ZStack {
            if let sample {
                if material == .glass {
                    SpotWallpaper(seed: Self.seed)
                    sheet(sample)
                } else {
                    SpotPictureStage(size: sample.size, radius: SpotTokens.cardRadius, seed: Self.seed) { sheet(sample) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, look ?? scheme)
        .overlay(alignment: .topTrailing) {
            SpotSegments("Look", selection: Binding(get: { look ?? scheme }, set: { look = $0 }), options: [("Dark", ColorScheme.dark), ("Light", ColorScheme.light)])
                .padding(SpotTokens.padding)
        }
        .onChange(of: output, initial: true) {
            sample = StillSheet(output: output)
        }
    }

    private func sheet(_ sample: StillSheet) -> some View {
        SpotSampleSheet(sheet: sample) {
            SpotSheetTitle(title: output.root?.value("title") ?? title, subtitle: output.root?.value("detail"))
        }
    }
}
