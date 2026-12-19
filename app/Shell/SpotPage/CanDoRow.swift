import OpenspotCore
import SwiftUI

struct CanDoRow: View {
    let row: SpotCanDo.Row
    let facts: [CanDoFact]

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SpotTokens.pageRowGap) {
            Text(row.rawValue)
                .frame(width: SpotTokens.canDoLabel, alignment: .leading)
            VStack(alignment: .leading, spacing: SpotTokens.canDoFactGap) {
                if facts.isEmpty {
                    HStack(spacing: SpotTokens.pageRowGap) {
                        Color.clear
                            .frame(width: SpotTokens.pageRowTile, height: SpotTokens.pageRowTile)
                        Text(row.none)
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(facts, id: \.words) { fact in
                    CanDoFactRow(fact: fact)
                }
            }
            Spacer(minLength: 0)
        }
    }
}
