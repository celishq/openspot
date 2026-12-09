import OpenspotCore
import SwiftUI

struct StorePreview: View {
    let store: Store
    let model: SpotsModel?
    let page: StorePage
    var isHero = false

    var body: some View {
        let samples = page.samples
        let shown = store.shown
        let sizes = shown.map { samples.sizes(of: $0.sample).filter { $0 != .sheet || (model != nil && !isHero) } } ?? []
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            if let shown, sizes.count > 1 || samples.all.count > 1 {
                HStack(spacing: SpotTokens.settingsValueGap) {
                    if sizes.count > 1 {
                        SpotSegments("Size", selection: Binding(get: { shown.size }, set: { store.show(size: $0) }), options: sizes.map { (title($0), $0) })
                    }
                    Spacer(minLength: 0)
                    if samples.all.count > 1 {
                        sampleSwitch(samples, shown: shown)
                    }
                }
            }
            stage(shown, samples: samples, sizes: sizes)
                .help(shown == nil ? "" : "Sample data. Clicks here run nothing and change nothing on your Mac.")
        }
    }

    private func sampleSwitch(_ samples: SpotSamples, shown: SampleChoice) -> some View {
        SpotStepMenu(
            label: "Sample", titles: samples.all.map(\.title),
            selection: Binding(get: { samples.all.firstIndex { $0.id == shown.sample } ?? 0 }, set: { store.show(sample: samples.all[$0].id) }),
            step: { store.step(samples: $0) }
        )
    }

    @ViewBuilder
    private func stage(_ shown: SampleChoice?, samples: SpotSamples, sizes: [SampleSize]) -> some View {
        Group {
            switch isHero && shown?.size == .sheet ? .card(samples.size) : shown?.size ?? .card(samples.size) {
            case .card(let size):
                let card = shown.map { samples.card(of: $0.sample, for: page.spot) }
                let preview = StoreCardPreview(spot: page.spot, face: card?.face ?? samples.face, size: size, scale: 1, state: card)
                    .contentShape(Rectangle())
                    .onTapGesture { if sizes.contains(.sheet) { store.show(size: .sheet) } }
                if isHero, let model {
                    preview.modifier(LibraryCardLift(model: model, id: page.id, size: size))
                } else {
                    preview
                }
            case .sheet:
                if let model, let sample = shown.flatMap({ samples.sample($0.sample) }) {
                    StoreSheetPreview(model: model, spot: page.spot, output: sample.frame)
                }
            }
        }
        .modifier(LibraryStageWell())
    }

    private func title(_ size: SampleSize) -> String {
        switch size {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        }
    }
}
