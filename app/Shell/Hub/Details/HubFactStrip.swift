import OpenspotCore
import SwiftUI

struct HubFactStrip: View {
    let model: SpotsModel
    let id: String
    let facts: StoreFacts
    let showsRuns: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            author
            Divider()
            cell("Version", facts.version, facts.date ?? "")
            Divider()
            cell("Size", facts.size, facts.files)
            if showsRuns {
                Divider()
                cell("Runs", facts.runs, facts.runsLine, wraps: true)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, SpotTokens.pageGroupGap)
    }

    @ViewBuilder
    private var author: some View {
        let cell = VStack(spacing: SpotTokens.pageLineGap) {
            Text("Author")
                .font(SpotType.pageCap)
                .foregroundStyle(.secondary)
            HStack(spacing: SpotTokens.hubRowPadding) {
                ForEach(facts.signers, id: \.account) { signer in
                    ChopFace(key: signer.account, chop: signer.chop, side: SpotTokens.chopFactSide, showsSeal: false, tilts: false)
                }
                Text(facts.author)
                    .font(SpotType.pageGroup)
                    .lineLimit(1)
            }
            Text(facts.isSigned ? "Signed" : "")
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, SpotTokens.pageGroupGap)
        .frame(maxWidth: .infinity)
        if facts.isSigned {
            Button { model.showSigners(of: id) } label: { cell.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .help("Show who signed each version")
        } else {
            cell
        }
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
