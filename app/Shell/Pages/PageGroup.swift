import OpenspotCore
import SwiftUI

struct PageGroup: View {
    let section: SectionConfiguration

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageGroupHeaderGap) {
            if !section.header.isEmpty {
                section.header
                    .padding(.horizontal, SpotTokens.pageRowInset)
            }
            if !section.content.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(section.content) { row in
                        if row.id != section.content.first?.id {
                            Divider()
                                .padding(.horizontal, SpotTokens.pageRowInset)
                        }
                        row
                            .padding(.horizontal, SpotTokens.pageRowInset)
                            .padding(.vertical, SpotTokens.pageRowPadding)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(row.containerValues.isPageTarget ? Color.accentColor.opacity(SpotTheme.settingsTarget) : .clear)
                    }
                }
                .clipShape(SpotRoundShape(radius: SpotTokens.pageGroupRadius))
                .spotGlass(in: SpotRoundShape(radius: SpotTokens.pageGroupRadius))
            }
        }
    }
}
