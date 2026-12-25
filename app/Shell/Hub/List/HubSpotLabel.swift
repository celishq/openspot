import OpenspotCore
import SwiftUI

struct HubSpotLabel<Icon: View>: View {
    let title: String
    let line: String
    let icon: Icon

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            icon
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                if !line.isEmpty {
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
        }
    }
}
