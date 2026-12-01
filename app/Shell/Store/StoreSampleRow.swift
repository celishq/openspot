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
                    if page.samples.hasMore {
                        Button(showsAll ? "Show Less" : "Show All") { showsAll.toggle() }
                            .buttonStyle(.link)
                            .foregroundStyle(SpotTheme.accent)
                    }
                }
            }
            VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
                if let first = forms.first {
                    unit(first)
                    if showsAll {
                        ForEach(forms.dropFirst()) { unit($0) }
                    }
                } else {
                    StoreCardPreview(spot: page.spot, face: .empty, size: page.samples.size, scale: 1)
                }
            }
            .padding(.horizontal, -SpotTokens.pageTileBleed)
        }
    }

    private func unit(_ forms: SampleForms) -> some View {
        StorePreviewUnit(label: forms.sample.title) {
            VStack(alignment: .leading, spacing: SpotTokens.pageTileGap) {
                if !forms.cards.isEmpty {
                    grid(forms)
                }
                if showsAll, forms.hasSheet, let model {
                    SpotSampleSheet(model: model, entry: SpotsModel.Entry(spot: page.spot, run: nil), frame: forms.sample.frame)
                }
            }
        }
    }

    private func grid(_ forms: SampleForms) -> some View {
        let corner = [SpotSize.small, .wide].filter(forms.cards.contains)
        let bands = [SpotSize.strip, .large].filter(forms.cards.contains)
        return VStack(alignment: .leading, spacing: SpotTokens.pageTileGap) {
            if !corner.isEmpty || forms.cards.contains(.square) {
                HStack(alignment: .top, spacing: SpotTokens.pageTileGap) {
                    if !corner.isEmpty {
                        VStack(alignment: .leading, spacing: SpotTokens.pageTileGap) {
                            ForEach(corner, id: \.self) { card($0, of: forms) }
                        }
                        .frame(width: SpotTokens.width(columns: SpotSize.wide.columns), alignment: .leading)
                    }
                    if forms.cards.contains(.square) {
                        card(.square, of: forms)
                    }
                }
            }
            ForEach(bands, id: \.self) { card($0, of: forms) }
        }
    }

    private func card(_ size: SpotSize, of forms: SampleForms) -> some View {
        StoreCardPreview(spot: page.spot, face: forms.sample.frame.face, size: size, scale: 1)
    }
}
