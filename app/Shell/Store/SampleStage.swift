import OpenspotCore
import SwiftUI

struct SampleStage<Lift: ViewModifier>: View {
    let spot: Spot
    let samples: SpotSamples
    let shown: SampleChoice?
    let showSize: (SampleSize) -> Void
    let showSample: (String) -> Void
    let lift: (SpotSize) -> Lift

    var body: some View {
        let sizes = shown.map { samples.sizes(of: $0.sample).filter { $0 != .sheet } } ?? []
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            if let shown, sizes.count > 1 || samples.all.count > 1 {
                HStack(spacing: SpotTokens.pageValueGap) {
                    if sizes.count > 1 {
                        SpotSegments("Size", selection: Binding(get: { shown.size }, set: showSize), options: sizes.map { (title($0), $0) })
                    }
                    Spacer(minLength: 0)
                    if samples.all.count > 1 {
                        sampleSwitch(shown)
                    }
                }
            }
            stage
                .help(shown == nil ? "" : "Sample data. Clicks here run nothing and change nothing on your Mac.")
            if let shown, samples.hidesView(of: shown.sample) {
                Text("This spot draws its card with its own code. You see it once you install the spot.")
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func sampleSwitch(_ shown: SampleChoice) -> some View {
        Picker("Sample", selection: Binding(get: { shown.sample }, set: showSample)) {
            ForEach(samples.all, id: \.id) { Text($0.title).tag($0.id) }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .fixedSize()
    }

    private var stage: some View {
        let size = if case .card(let size)? = shown?.size { size } else { samples.size }
        let card = shown.map { samples.card(of: $0.sample, for: spot) }
        return CardPreview(spot: spot, face: card?.face ?? samples.face, size: size, scale: 1, state: card)
            .modifier(lift(size))
            .modifier(HubStageWell())
    }

    private func title(_ size: SampleSize) -> String {
        switch size {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        }
    }
}
