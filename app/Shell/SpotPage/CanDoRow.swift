import OpenspotCore
import SwiftUI

struct CanDoRow: View {
    let row: SpotCanDo.Row
    let facts: [ReviewSentence]

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SpotTokens.pageRowGap) {
            Text(row.rawValue)
                .foregroundStyle(.secondary)
                .frame(width: SpotTokens.canDoLabel, alignment: .leading)
            VStack(alignment: .leading, spacing: SpotTokens.canDoFactGap) {
                if facts.isEmpty {
                    HStack(spacing: SpotTokens.pageRowGap) {
                        Color.clear
                            .frame(width: SpotTokens.pageRowTile, height: SpotTokens.pageRowTile)
                        Text(SpotCanDo.nothing)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(facts, id: \.words) { fact in
                    ReviewSentenceRow(sentence: fact)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
