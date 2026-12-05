import OpenspotCore
import SwiftUI

struct StorePreview: View {
    let store: Store
    let model: SpotsModel?
    let page: StorePage

    var body: some View {
        let shown = store.shown
        let samples = page.samples
        let forms = samples.forms(of: shown.sample).filter { $0 != .sheet || model != nil }
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            if forms.count > 1 || samples.forms.count > 1 {
                HStack(spacing: SpotTokens.settingsValueGap) {
                    if forms.count > 1 {
                        SpotSegments("Size", selection: Binding(get: { shown.form }, set: { store.show(form: $0) }), options: forms.map { (title($0), $0) })
                    }
                    Spacer(minLength: 0)
                    if samples.forms.count > 1 {
                        sampleSwitch(samples)
                    }
                }
            }
            stage(shown, samples: samples, forms: forms)
            if !samples.forms.isEmpty {
                Text("Sample data. Clicks here run nothing and change nothing on your Mac.")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func sampleSwitch(_ samples: SpotSamples) -> some View {
        HStack(spacing: SpotTokens.storeMarkGap) {
            Button { store.step(samples: -1) } label: { Image(systemName: "chevron.left") }
                .help("Previous Sample")
            Picker("Sample", selection: Binding(get: { store.shown.sample }, set: { store.show(sample: $0) })) {
                ForEach(samples.forms.indices, id: \.self) { index in
                    Text(samples.forms[index].sample.title).tag(index)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            Button { store.step(samples: 1) } label: { Image(systemName: "chevron.right") }
                .help("Next Sample")
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private func stage(_ shown: SampleChoice, samples: SpotSamples, forms: [SampleForm]) -> some View {
        Group {
            switch shown.form {
            case .card(let size):
                StoreCardPreview(spot: page.spot, face: samples.face(of: shown.sample), size: size, scale: 1)
                    .contentShape(Rectangle())
                    .onTapGesture { if forms.contains(.sheet) { store.show(form: .sheet) } }
            case .sheet:
                if let model, samples.forms.indices.contains(shown.sample) {
                    StoreSheetPreview(model: model, spot: page.spot, output: samples.forms[shown.sample].sample.frame)
                }
            }
        }
        .padding(SpotTokens.storeTilePadding)
        .frame(maxWidth: .infinity, minHeight: SpotTokens.storeStageHeight)
        .background(SpotTheme.ink.opacity(SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }

    private func title(_ form: SampleForm) -> String {
        switch form {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        }
    }
}
