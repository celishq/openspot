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
        ZStack(alignment: .topLeading) {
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
                if run.isOwner { OwnerMark() }
            }
            if let key = run.author.shortKey {
                Text(key)
                    .font(SpotType.pageLead)
                    .monospaced()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(run.line)
                .font(SpotType.pageLead)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
