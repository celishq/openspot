import SwiftUI

struct HubOfferLabel: View {
    let title: String
    let isRunning: Bool

    var body: some View {
        ZStack {
            Text(title)
                .spotShown(!isRunning)
            ProgressView()
                .controlSize(.small)
                .spotShown(isRunning)
        }
    }
}
