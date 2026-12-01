import OpenspotCore
import SwiftUI

struct ChopBarrelLines: View, @preconcurrency Animatable {
    enum Part {
        case lead, detail
    }

    let runs: [SignedRun]
    let barrel: ChopBarrel
    let part: Part
    var front: Double

    var animatableData: Double {
        get { front }
        set { front = newValue }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(runs.indices, id: \.self) { index in
                let opacity = barrel.linesOpacity(of: index, front: front)
                if opacity > 0 {
                    lines(runs[index]).opacity(opacity)
                }
            }
        }
    }

    @ViewBuilder
    private func lines(_ run: SignedRun) -> some View {
        switch part {
        case .lead:
            VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                HStack(spacing: SpotTokens.storeMarkPadding) {
                    Text(run.author.name).font(SpotType.title).lineLimit(1)
                    if run.isOwner {
                        Text("Owner")
                            .font(SpotType.small)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, SpotTokens.storeMarkPadding)
                            .padding(.vertical, SpotTokens.storeMarkGap)
                            .background(SpotTheme.ink.opacity(SpotTheme.hover), in: Capsule())
                    }
                }
                Text(run.line)
                    .font(SpotType.settingsPageLine)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        case .detail:
            VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                if let origin = run.origin {
                    Text(origin)
                }
                Text("Account \(run.author.account)")
                    .textSelection(.enabled)
            }
            .font(SpotType.settingsPageLine)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}
