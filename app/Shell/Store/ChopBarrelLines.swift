import OpenspotCore
import SwiftUI

struct ChopBarrelLines: View, @preconcurrency Animatable {
    let runs: [SignedRun]
    let barrel: ChopBarrel
    var front: Double

    var animatableData: Double {
        get { front }
        set { front = newValue }
    }

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(runs.indices, id: \.self) { index in
                let opacity = barrel.linesOpacity(of: index, front: front)
                if opacity > 0 {
                    lines(runs[index]).opacity(opacity)
                }
            }
        }
    }

    private func lines(_ run: SignedRun) -> some View {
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
                .lineLimit(SpotTokens.chopBarrelLines)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
