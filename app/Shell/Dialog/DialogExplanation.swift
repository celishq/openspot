import OpenspotCore
import SwiftUI

struct DialogExplanation: View {
    let symbol: String
    let color: Color
    let title: String
    let line: String
    var heading: String?
    let facts: [SettingsFact]
    var factColor: Color?
    var states: [SpotReadiness] = []
    var note: String?
    var width = SpotTokens.pageSheetWidth
    var doneTitle = "Done"
    var done: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.dialogGap) {
            DialogHead(title: title, line: line, symbol: symbol, color: color)
            if let heading {
                Text(heading)
                    .font(SpotType.heading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: heading == nil ? SpotTokens.pageSheetGap : SpotTokens.timelineGap) {
                ForEach(facts, id: \.self) { fact in
                    self.fact(fact)
                }
            }
            if !states.isEmpty {
                VStack(alignment: .leading, spacing: SpotTokens.pageRowGap) {
                    ForEach(states, id: \.self) { state in
                        DialogRow(alignment: .center) {
                            Circle().fill(SpotTheme.settingsState(state)).frame(width: SpotTokens.pageDot, height: SpotTokens.pageDot)
                        } words: {
                            Text("\(Text(state.word).fontWeight(.medium))  \(Text(state.line).foregroundStyle(.secondary))")
                        }
                    }
                }
                .padding(.vertical, SpotTokens.pageRowGap)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.pagePlaceRadius))
            }
            if let note {
                Text(note)
                    .font(SpotType.detail)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let done {
                DialogFoot {
                    Button(action: done) { KeyLabel(title: doneTitle, key: "↩") }
                    .buttonStyle(.dialogMain)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .dialogFrame(width: width)
    }

    private func fact(_ fact: SettingsFact) -> some View {
        DialogRow(alignment: fact.detail.isEmpty ? .center : .top) {
            Image(systemName: fact.symbol)
                .font(fact.detail.isEmpty ? SpotType.body : SpotType.pageFact)
                .foregroundStyle(fact.isWarning ? SpotTheme.settingsLate : factColor ?? color)
        } words: {
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text(fact.text)
                    .fontWeight(fact.detail.isEmpty ? .regular : .semibold)
                    .fixedSize(horizontal: false, vertical: true)
                if !fact.detail.isEmpty {
                    Text(fact.detail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
