import OpenspotCore
import SwiftUI

struct StoreSheetPreview: View {
    let model: SpotsModel
    let spot: Spot
    let output: Frame
    @State private var sample: (panel: SheetParts?, list: ItemList)?

    var body: some View {
        StorePreviewUnit(label: "Sheet") {
            SpotSampleSheet(panel: sample?.panel, list: sample?.list ?? ItemList(), search: spot.name) {
                HStack(spacing: SpotTokens.wordsGap) {
                    SpotGlyph(entry: SpotsModel.Entry(spot: spot, run: nil))
                    SpotSheetTitle(title: spot.name, subtitle: spot.subtitle)
                }
            }
            .environment(\.spotViewPlace, SpotViewPlace(model: model, place: .sample))
            .environment(\.spotViewDates, spot.viewDates)
            .task(id: spot.id) {
                for view in spot.views.values { await SpotViews.shared.load(view) }
                sample = (SheetParts(output: output), SpotSheetPicture.list(of: output))
            }
        }
    }
}
