import SwiftUI

struct PanelDragArea: View {
    let isOn: Bool

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .modifier(PanelDragGrip(isOn: isOn))
    }
}
