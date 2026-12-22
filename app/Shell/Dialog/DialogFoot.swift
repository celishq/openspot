import OpenspotCore
import SwiftUI

struct DialogFoot<Leading: View, Buttons: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack {
            leading
            Spacer()
            buttons
        }
    }
}

extension DialogFoot where Leading == EmptyView {
    init(@ViewBuilder buttons: () -> Buttons) {
        self.init(leading: { EmptyView() }, buttons: buttons)
    }
}
