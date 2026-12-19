import OpenspotCore
import SwiftUI

struct DialogFoot<Buttons: View>: View {
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: SpotTokens.dialogButtonGap) { buttons }
            .buttonStyle(DialogButtonStyle())
            .padding(.top, SpotTokens.dialogFootTop)
    }
}
