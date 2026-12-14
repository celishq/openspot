import OpenspotCore
import SwiftUI

struct HubAccountLabel<Icon: View>: View {
    let item: HubListItem
    let icon: Icon

    var body: some View {
        HStack(spacing: SpotTokens.hubRowPadding) {
            icon
            VStack(alignment: .leading) {
                Text(item.title)
                    .fontWeight(.semibold)
                Text(item.line)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
    }
}
