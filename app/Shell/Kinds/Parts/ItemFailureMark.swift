import OpenspotCore
import SwiftUI

struct ItemFailureMark: View {
    let failure: () -> String?
    let tips: SpotsModel?
    let id: String

    var isShown: Bool {
        failure() != nil
    }

    var body: some View {
        if let text = failure() {
            let mark = Image(systemName: "exclamationmark.triangle.fill")
                .font(SpotType.body)
                .foregroundStyle(SpotTheme.ink)
                .accessibilityLabel("Last run failed")
            if let tips { mark.modifier(SpotFailureTip(model: tips, id: id, text: text)) } else { mark.help(text) }
        }
    }
}
