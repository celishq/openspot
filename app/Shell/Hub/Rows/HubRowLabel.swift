import OpenspotCore
import SwiftUI

struct HubRowLabel<Icon: View>: View {
    let item: HubListItem
    let icon: Icon

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            icon
            VStack(alignment: .leading, spacing: 0) {
                Text(item.title)
                if !item.line.isEmpty {
                    Text(item.line)
                        .font(.subheadline)
                        .fontWeight(.regular)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
        }
    }
}
