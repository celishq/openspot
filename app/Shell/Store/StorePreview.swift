import OpenspotCore
import SwiftUI

struct StorePreview: View {
    let store: Store
    let model: SpotsModel?
    let page: StorePage

    var body: some View {
        let shown = store.shown
        let samples = page.samples
        let sizes = samples.sizes(of: shown.sample).filter { $0 != .sheet || model != nil }
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            if sizes.count > 1 || samples.all.count > 1 {
                HStack(spacing: SpotTokens.settingsValueGap) {
                    if sizes.count > 1 {
                        SpotSegments("Size", selection: Binding(get: { shown.size }, set: { store.show(size: $0) }), options: sizes.map { (title($0), $0) })
                    }
                    Spacer(minLength: 0)
                    if samples.all.count > 1 {
                        sampleSwitch(samples)
                    }
                }
            }
            stage(shown, samples: samples, sizes: sizes)
            if !samples.all.isEmpty {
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
                ForEach(samples.all.indices, id: \.self) { index in
                    Text(samples.all[index].title).tag(index)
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
    private func stage(_ shown: SampleChoice, samples: SpotSamples, sizes: [SampleSize]) -> some View {
        Group {
            switch shown.size {
            case .card(let size):
                StoreCardPreview(spot: page.spot, face: samples.face(of: shown.sample), size: size, scale: 1)
                    .contentShape(Rectangle())
                    .onTapGesture { if sizes.contains(.sheet) { store.show(size: .sheet) } }
            case .sheet:
                if let model, samples.all.indices.contains(shown.sample) {
                    StoreSheetPreview(model: model, spot: page.spot, output: samples.all[shown.sample].frame)
                }
            }
        }
        .padding(SpotTokens.storeTilePadding)
        .frame(maxWidth: .infinity, minHeight: SpotTokens.storeStageHeight)
        .background(SpotTheme.ink.opacity(SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
    }

    private func title(_ size: SampleSize) -> String {
        switch size {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        }
    }
}
