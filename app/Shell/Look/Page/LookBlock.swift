import OpenspotCore
import SwiftUI

struct LookBlock<Content: View>: View {
    var title: String?
    @ViewBuilder let content: Content

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageLookBlockCorner)
        VStack(alignment: .leading, spacing: SpotTokens.pageLookWords) {
            if let title {
                Text(title)
                    .font(SpotType.pageGroup)
                    .padding(.leading, SpotTokens.pageLookWords)
            }
            VStack(alignment: .leading, spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows.indices, id: \.self) { index in
                        if index > 0 { Divider().padding(.horizontal, SpotTokens.pageLookBlockInset) }
                        rows[index]
                            .padding(.horizontal, SpotTokens.pageLookBlockInset)
                            .padding(.vertical, SpotTokens.pageLookBlockRow)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .padding(.vertical, SpotTokens.pageLookWords)
            .background(Color.primary.opacity(SpotTheme.settingsQuieterFill), in: shape)
        }
    }
}
