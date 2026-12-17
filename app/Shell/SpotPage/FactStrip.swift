import OpenspotCore
import SwiftUI

struct FactStrip: View {
    let page: SpotPage

    var body: some View {
        let facts = page.facts
        HStack(alignment: .top, spacing: 0) {
            if !page.history.isSigned {
                cell("Author", page.author, page.origin, wraps: true)
                Divider()
            }
            if !page.isCore {
                cell("Version", facts.version, facts.date ?? "")
                Divider()
            }
            cell("Size", facts.size, facts.files)
            Divider()
            cell("Runs", facts.runs, facts.runsLine, wraps: true)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, SpotTokens.pageGroupGap)
    }

    private func cell(_ name: String, _ value: String, _ line: String, wraps: Bool = false) -> some View {
        VStack(spacing: SpotTokens.pageLineGap) {
            Text(name)
                .font(SpotType.pageCap)
                .foregroundStyle(.secondary)
            Text(value)
                .font(SpotType.pageGroup)
                .lineLimit(1)
            Text(line)
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(wraps ? nil : 1)
        }
        .padding(.horizontal, SpotTokens.pageGroupGap)
        .frame(maxWidth: .infinity)
    }
}
