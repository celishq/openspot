import AppKit
import OpenspotCore
import SwiftUI

struct StorePreview: View {
    let store: Store
    let model: SpotsModel?
    let page: StorePage
    @State private var wallpaper: CGImage?

    var body: some View {
        let samples = page.samples
        let shown = store.shown
        let sizes = shown.map { samples.sizes(of: $0.sample).filter { $0 != .sheet || model != nil } } ?? []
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
            if shown != nil {
                Text("Sample data. Clicks here run nothing and change nothing on your Mac.")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
            }
        }
        .task {
            guard let screen = NSScreen.main else { return }
            wallpaper = await DesktopPicture.blurred(for: screen)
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
            switch shown?.size ?? .card(samples.size) {
            case .card(let size):
                StoreCardPreview(spot: page.spot, face: shown.map { samples.face(of: $0.sample) } ?? samples.face, size: size, scale: 1)
                    .contentShape(Rectangle())
                    .onTapGesture { if sizes.contains(.sheet) { store.show(size: .sheet) } }
            case .sheet:
                if let model, let sample = shown.flatMap({ samples.sample($0.sample) }) {
                    StoreSheetPreview(model: model, spot: page.spot, output: sample.frame)
                }
            }
        }
        .padding(SpotTokens.storeTilePadding)
        .frame(maxWidth: .infinity, minHeight: SpotTokens.storeStageHeight)
        .background { ground.clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius)) }
    }

    @ViewBuilder
    private var ground: some View {
        if let wallpaper {
            Color.clear
                .overlay { Image(decorative: wallpaper, scale: 1).resizable().scaledToFill() }
                .clipped()
                .allowsHitTesting(false)
        } else {
            SpotTheme.ink.opacity(SpotTheme.hover)
        }
    }

    private func title(_ size: SampleSize) -> String {
        switch size {
        case .card(let size): "\(size.columns)×\(size.rows)"
        case .sheet: "Sheet"
        }
    }
}
