import OpenspotCore
import SwiftUI

struct StoreSampleRow: View {
    let model: SpotsModel?
    let page: StorePage

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: SpotTokens.settingsSheetGap) {
                ForEach(page.samples.forms) { forms in
                    StorePreviewUnit(label: forms.sample.title) { group(forms) }
                }
                if page.samples.forms.isEmpty {
                    StoreCardPreview(spot: page.spot, face: .empty, size: page.samples.size, scale: 1)
                }
            }
            .padding(.horizontal, SpotTokens.pageTileBleed)
        }
        .scrollIndicators(.never)
        .padding(.horizontal, -SpotTokens.pageTileBleed)
    }

    private func group(_ forms: SampleForms) -> some View {
        HStack(alignment: .top, spacing: SpotTokens.pageTileGap) {
            if forms.hasSheet, let model {
                SpotSampleSheet(model: model, entry: SpotsModel.Entry(spot: page.spot, run: nil), frame: forms.sample.frame, scale: SpotTokens.storeSampleScale)
            }
            if !forms.rows.isEmpty {
                cards(forms, scale: SpotTokens.storeSampleScale)
            }
        }
    }

    private func cards(_ forms: SampleForms, scale: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageTileGap * scale) {
            ForEach(forms.rows, id: \.self) { row in
                HStack(alignment: .top, spacing: SpotTokens.pageTileGap * scale) {
                    ForEach(row, id: \.self) { size in
                        StoreCardPreview(spot: page.spot, face: forms.sample.frame.face, size: size, scale: scale)
                    }
                }
            }
        }
    }
}
