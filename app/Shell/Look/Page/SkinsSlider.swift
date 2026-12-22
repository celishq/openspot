import OpenspotCore
import SwiftUI

struct SkinsSlider: View {
    let title: String
    var symbol: String?
    let value: Double
    let range: ClosedRange<Double>
    let change: (Double) -> Void
    var editing: (Bool) -> Void = { _ in }

    var body: some View {
        HStack(spacing: SpotTokens.skinsRowGap) {
            if let symbol {
                Image(systemName: symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: SpotTokens.pageLookSymbol)
            }
            Text(title)
                .font(SpotType.pageLine)
                .lineLimit(1)
                .frame(width: SpotTokens.skinsTitleWidth, alignment: .leading)
            Slider(value: Binding(get: { value }, set: change), in: range, onEditingChanged: editing)
                .controlSize(.small)
                .accessibilityLabel(title)
            Text("\(percent)%")
                .font(SpotType.pageLine)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: SpotTokens.pageLookPercent, alignment: .trailing)
        }
        .frame(minHeight: SpotTokens.skinsRow)
    }

    private var percent: Int {
        let span = range.upperBound - range.lowerBound
        return span > 0 ? Int(((value - range.lowerBound) / span * 100).rounded()) : 0
    }
}
