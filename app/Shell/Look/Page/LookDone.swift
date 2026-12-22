import OpenspotCore
import SwiftUI

struct LookDone: View {
    let step: String
    let back: () -> Void

    var body: some View {
        Button(action: back) {
            Image(systemName: "checkmark")
                .font(SpotType.pageLine.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: SpotTokens.lookMoreSide, height: SpotTokens.lookMoreSide)
                .spotGlass(.regular.interactive(), in: Circle())
                .contentShape(Circle())
                .modifier(LookHover())
        }
        .buttonStyle(.plain)
        .help("Done, back to \(step)")
        .accessibilityLabel("Done")
    }
}
