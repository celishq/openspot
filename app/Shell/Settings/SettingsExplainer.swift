import OpenspotCore
import SwiftUI

struct SettingsExplainer: View {
    let symbol: String
    let color: Color
    let title: String
    let line: String
    let facts: [SettingsFact]
    var states: [SpotReadiness] = []
    var done: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageSheetGap) {
            VStack(spacing: SpotTokens.pageTitleGap) {
                SettingsTile(symbol: symbol, color: color, side: SpotTokens.pageExplainerIcon)
                    .padding(.bottom, SpotTokens.pageTitleGap)
                Text(title)
                    .font(SpotType.pageTitle)
                Text(line)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: SpotTokens.pageSheetGap) {
                ForEach(facts, id: \.self) { fact in
                    self.fact(fact)
                }
            }
            if !states.isEmpty {
                VStack(alignment: .leading, spacing: SpotTokens.pageRowGap) {
                    ForEach(states, id: \.self) { state in
                        HStack(spacing: SpotTokens.pageRowGap) {
                            Circle().fill(SpotTheme.settingsState(state)).frame(width: SpotTokens.pageDot, height: SpotTokens.pageDot)
                                .frame(width: SpotTokens.pageFactSymbol)
                            Text("\(Text(state.word).fontWeight(.medium))  \(Text(state.line).foregroundStyle(.secondary))")
                        }
                    }
                }
                .padding(SpotTokens.pageRowGap)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.pagePlaceRadius))
            }
            if let done {
                HStack {
                    Spacer()
                    Button("Done", action: done)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
                .controlSize(.large)
                .padding(.top, SpotTokens.pageSheetTop)
            }
        }
    }

    private func fact(_ fact: SettingsFact) -> some View {
        HStack(alignment: .top, spacing: SpotTokens.pageRowGap) {
            Image(systemName: fact.symbol)
                .font(SpotType.pageFact)
                .foregroundStyle(fact.isWarning ? SpotTheme.settingsLate : color)
                .frame(width: SpotTokens.pageFactSymbol)
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text(fact.text)
                    .fontWeight(fact.detail.isEmpty ? .regular : .semibold)
                if !fact.detail.isEmpty {
                    Text(fact.detail)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
