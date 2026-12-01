import OpenspotCore
import SwiftUI

struct StoreShots: View {
    let model: SpotsModel?
    let page: StorePage
    @Binding var shot: StoreShot?

    var body: some View {
        let shown = shot ?? page.samples.mainShot
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            if page.samples.shots.count > 1, let shown {
                Picker("Size", selection: Binding(get: { shown }, set: { shot = $0 })) {
                    ForEach(page.samples.shots, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: SpotTokens.pageTileGap) {
                    ForEach(page.samples.all) { sample in
                        StorePreviewUnit(label: sample.title) { picture(of: sample, as: shown) }
                    }
                    if page.samples.all.isEmpty {
                        StoreCardPreview(spot: page.spot, face: .empty, size: page.samples.size, scale: 1)
                    }
                }
                .padding(.horizontal, SpotTokens.pageTileBleed)
            }
            .scrollIndicators(.never)
            .padding(.horizontal, -SpotTokens.pageTileBleed)
        }
    }

    @ViewBuilder
    private func picture(of sample: SpotSample, as shot: StoreShot?) -> some View {
        switch shot {
        case .card(let size):
            StoreCardPreview(spot: page.spot, face: sample.frame.face, size: size, scale: min(1, SpotTokens.storeRowWidth / SpotTokens.width(columns: size.columns)))
        case .sheet:
            if let model {
                SpotSampleSheet(model: model, entry: SpotsModel.Entry(spot: page.spot, run: nil), frame: sample.frame)
            }
        case nil:
            EmptyView()
        }
    }
}
