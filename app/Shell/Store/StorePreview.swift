import OpenspotCore
import SwiftUI

struct StorePreview: View {
    let store: Store
    let model: SpotsModel
    let page: StorePage

    var body: some View {
        let samples = page.samples
        let shown = store.shown
        let sizes = shown.map { samples.sizes(of: $0.sample).filter { $0 != .sheet } } ?? []
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            if let shown, sizes.count > 1 || samples.all.count > 1 {
                HStack(spacing: SpotTokens.pageValueGap) {
                    if sizes.count > 1 {
                        SpotSegments("Size", selection: Binding(get: { shown.size }, set: { store.show(size: $0) }), options: sizes.map { (title($0), $0) })
                    }
                    Spacer(minLength: 0)
                    if samples.all.count > 1 {
                        sampleSwitch(samples, shown: shown)
                    }
                }
            }
            stage(shown, samples: samples)
                .help(shown == nil ? "" : "Sample data. Clicks here run nothing and change nothing on your Mac.")
            if let shown, samples.hidesView(of: shown.sample) {
                Text("This spot draws its card with its own code. You see it once you install the spot.")
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func sampleSwitch(_ samples: SpotSamples, shown: SampleChoice) -> some View {
        Picker("Sample", selection: Binding(get: { shown.sample }, set: { store.show(sample: $0) })) {
            ForEach(samples.all, id: \.id) { Text($0.title).tag($0.id) }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
    }

    @ViewBuilder
    private func stage(_ shown: SampleChoice?, samples: SpotSamples) -> some View {
        Group {
            let size = if case .card(let size)? = shown?.size { size } else { samples.size }
            let card = shown.map { samples.card(of: $0.sample, for: page.spot) }
            CardPreview(spot: page.spot, face: card?.face ?? samples.face, size: size, scale: 1, state: card)
                .modifier(HubCardLift(model: model, id: page.id, size: size))
        }
        .modifier(HubStageWell())
    }

    private func title(_ size: SampleSize) -> String {
        switch size {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        }
    }
}
