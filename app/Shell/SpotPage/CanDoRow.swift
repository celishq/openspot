import OpenspotCore
import SwiftUI

struct CanDoRow: View {
    let row: SpotCanDo.Row
    let facts: [ReviewSentence]

    var body: some View {
        HStack(alignment: .top, spacing: SpotTokens.pageRowGap) {
            Text(row.rawValue)
                .font(SpotType.strong)
                .foregroundStyle(.secondary)
                .frame(width: SpotTokens.canDoLabel, height: SpotTokens.pageRowTile, alignment: .leading)
            VStack(alignment: .leading, spacing: SpotTokens.canDoFactGap) {
                if facts.isEmpty {
                    Text(SpotCanDo.nothing)
                        .foregroundStyle(.secondary)
                        .frame(height: SpotTokens.pageRowTile)
                }
                ForEach(facts, id: \.words) { fact in
                    ReviewSentenceRow(sentence: fact)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
