import OpenspotCore
import SwiftUI

extension PageView {
    @ViewBuilder
    func canDoGroup(_ page: StorePage) -> some View {
        if !page.sentences.isEmpty {
            group("What It Can Do") {
                ForEach(page.sentences, id: \.words) { sentence in
                    Label {
                        Text(sentence.words)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: sentence.symbol)
                            .foregroundStyle(.secondary)
                            .frame(width: SpotTokens.storeMarkerWidth)
                    }
                }
            }
        }
    }

    @ViewBuilder
    func summary(_ page: StorePage) -> some View {
        if let summary = page.summary {
            bare {
                Text(summary)
                    .font(SpotType.settingsPageLine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
            }
        }
    }
}
