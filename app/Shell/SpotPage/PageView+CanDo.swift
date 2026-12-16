import OpenspotCore
import SwiftUI

extension PageView {
    @ViewBuilder
    func canDoGroup(_ page: SpotPage) -> some View {
        if !page.sentences.isEmpty {
            group("What It Can Do") {
                ForEach(page.sentences, id: \.words) { sentence in
                    ReviewSentenceRow(sentence: sentence)
                }
            }
        }
    }
}
