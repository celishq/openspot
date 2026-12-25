import OpenspotCore
import SwiftUI

struct HubRowLabel<Icon: View>: View {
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
                        .fontWeight(.regular)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
        }
    }
}
