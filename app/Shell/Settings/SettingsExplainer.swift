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
        VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
            VStack(spacing: SpotTokens.settingsTitleGap) {
                SettingsTile(symbol: symbol, color: color, side: SpotTokens.settingsExplainerIcon)
                    .padding(.bottom, SpotTokens.settingsTitleGap)
                Text(title)
                    .font(SpotType.settingsTitle)
                Text(line)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
                ForEach(facts, id: \.self) { fact in
                    self.fact(fact)
                }
            }
            if !states.isEmpty {
                VStack(alignment: .leading, spacing: SpotTokens.settingsRowGap) {
                    ForEach(states, id: \.self) { state in
                        HStack(spacing: SpotTokens.settingsRowGap) {
                            Circle().fill(SpotTheme.settingsState(state)).frame(width: SpotTokens.settingsDot, height: SpotTokens.settingsDot)
                                .frame(width: SpotTokens.settingsFactSymbol)
                            Text("\(Text(state.word).fontWeight(.medium))  \(Text(state.line).foregroundStyle(.secondary))")
                        }
                    }
                }
                .padding(SpotTokens.settingsRowGap)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.settingsPlaceRadius))
            }
            if let done {
                HStack {
                    Spacer()
                    Button("Done", action: done)
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                }
                .controlSize(.large)
                .padding(.top, SpotTokens.settingsSheetTop)
            }
        }
    }

    private func fact(_ fact: SettingsFact) -> some View {
        HStack(alignment: .top, spacing: SpotTokens.settingsRowGap) {
            Image(systemName: fact.symbol)
                .font(SpotType.settingsFact)
                .foregroundStyle(fact.isWarning ? SpotTheme.settingsLate : color)
                .frame(width: SpotTokens.settingsFactSymbol)
            VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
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
