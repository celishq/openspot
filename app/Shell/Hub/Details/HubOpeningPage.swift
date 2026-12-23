import OpenspotCore
import SwiftUI

struct HubOpeningPage: View {
    let opening: HubOpening

    var body: some View {
        VStack(spacing: SpotTokens.hubHeroGap) {
            Text(opening.title)
                .font(SpotType.pageHero)
                .foregroundStyle(.primary)
            if let failure = opening.failure {
                Text(failure)
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Opening \(opening.title)")
            }
        }
        .padding(SpotTokens.hubMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
