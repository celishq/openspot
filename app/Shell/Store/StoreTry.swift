import OpenspotCore
import SwiftUI

struct StoreTry: View {
    let model: SpotsModel
    let spot: Spot
    let forms: [SampleForms]
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            Text("Try \(spot.name)")
                .font(SpotType.settingsGroup)
            ViewThatFits(in: .vertical) {
                samples
                ScrollView { samples }
                    .frame(height: SpotTokens.storeTryHeight)
            }
            HStack {
                Text("Sample data. Clicks here run nothing and change nothing on your Mac.")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                Spacer(minLength: SpotTokens.settingsTrailingGap)
                Button("Done", action: done)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(SpotTokens.settingsSheetPadding)
    }

    private var samples: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
            ForEach(forms) { sample in
                VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
                    if forms.count > 1 {
                        Text(sample.sample.title)
                            .font(SpotType.settingsLine)
                            .foregroundStyle(.secondary)
                    }
                    HStack(alignment: .top, spacing: SpotTokens.settingsSheetGap) {
                        StoreSizes(spot: spot, face: sample.sample.frame.face, sizes: SpotSize.all, width: SpotTokens.storeTryWidth)
                        if sample.hasSheet {
                            StorePreviewUnit(label: "Sheet") {
                                StoreSheetPreview(model: model, spot: spot, output: sample.sample.frame)
                            }
                        }
                    }
                }
            }
        }
    }
}
