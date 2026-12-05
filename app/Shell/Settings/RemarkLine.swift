import OpenspotCore
import SwiftUI

struct RemarkLine: View {
    let remark: Remark

    var body: some View {
        HStack(spacing: SpotTokens.settingsUseGap) {
            Label {
                Text(remark.text)
            } icon: {
                if let symbol = remark.symbol { Image(systemName: symbol) }
            }
            .foregroundStyle(SpotTheme.settingsTone(remark.tone))
            if let detail = remark.detail {
                Text(detail).font(.body.monospaced()).foregroundStyle(.secondary)
            }
        }
    }
}
