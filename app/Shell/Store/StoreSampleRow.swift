import OpenspotCore
import SwiftUI

struct StoreSampleRow: View {
    let model: SpotsModel?
    let page: StorePage
    @Binding var showsAll: Bool

    var body: some View {
        let forms = page.samples.forms
        VStack(alignment: .leading, spacing: SpotTokens.chopGap) {
            if !forms.isEmpty {
                HStack(alignment: .firstTextBaseline) {
                    Text("Samples").font(SpotType.settingsGroup)
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    if forms.count > 1 {
                        Button(showsAll ? "Show Less" : "Show All") { showsAll.toggle() }
                            .buttonStyle(.link)
                            .foregroundStyle(SpotTheme.accent)
                    }
                }
            }
            Group {
                if forms.isEmpty {
                    StoreCardPreview(spot: page.spot, face: .empty, size: page.samples.size, scale: 1)
                } else if showsAll {
                    WrapRow(spacing: SpotTokens.settingsSheetGap) {
                        ForEach(forms) { unit($0) }
                    }
                } else {
                    ViewThatFits(in: .horizontal) {
                        row(Array(forms.prefix(2)))
                        row(Array(forms.prefix(1)))
                    }
                }
            }
            .padding(.horizontal, -SpotTokens.pageTileBleed)
        }
    }

    private func row(_ forms: [SampleForms]) -> some View {
        HStack(alignment: .top, spacing: SpotTokens.settingsSheetGap) {
            ForEach(forms) { unit($0) }
        }
    }

    private func unit(_ forms: SampleForms) -> some View {
        StorePreviewUnit(label: forms.sample.title) { group(forms) }
    }

    private func group(_ forms: SampleForms) -> some View {
        HStack(alignment: .top, spacing: SpotTokens.pageTileGap) {
            if forms.hasSheet, let model {
                SpotSampleSheet(model: model, entry: SpotsModel.Entry(spot: page.spot, run: nil), frame: forms.sample.frame)
            }
            if !forms.rows.isEmpty {
                cards(forms)
            }
        }
    }

    private func cards(_ forms: SampleForms) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageTileGap) {
            ForEach(forms.rows, id: \.self) { row in
                HStack(alignment: .top, spacing: SpotTokens.pageTileGap) {
                    ForEach(row, id: \.self) { size in
                        StoreCardPreview(spot: page.spot, face: forms.sample.frame.face, size: size, scale: 1)
                    }
                }
            }
        }
    }
}
